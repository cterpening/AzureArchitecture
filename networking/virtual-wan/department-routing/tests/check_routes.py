"""Predict both Azure deployments and resolve department routes from actual ARM resources."""
import argparse
import base64
from ipaddress import ip_address, ip_network
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"
PEER = f"/subscriptions/{SUB}/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/branch/peerings/AzurePrivatePeering"


def snapshot(bicep, work, peer, reject=False):
    template = work / "azure.json"
    if not template.exists():
        subprocess.run([bicep, "build", str(ROOT / "bicep/main.bicep"), "--outfile", str(template)], check=True)
    params = work / "case.bicepparam"
    public_key = (ROOT.parents[2] / "scripts/fixtures/terraform-test.pub").read_text().strip()
    params.write_text(f"using './azure.json'\nparam sshPublicKey = '{public_key}'\nparam branchPeeringId = '{peer}'\n", encoding="utf-8")
    command = [bicep, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "departments",
               "--location", "eastus2", "--subscription-id", SUB]
    result = subprocess.run(command, capture_output=True, text=True)
    if reject:
        assert result.returncode and "full ExpressRoute" in result.stdout + result.stderr
        return
    assert result.returncode == 0, result.stdout + result.stderr
    return json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]


def verify(graph, has_branch):
    def kind(key):
        return [r for r in graph if r["type"].split("/")[-1].lower() == key.lower()]

    nets = {r["id"]: r for r in kind("virtualNetworks")}
    keys = {rid: net["name"].split("-")[-1] for rid, net in nets.items()}
    prefixes = {keys[rid]: net["properties"]["addressSpace"]["addressPrefixes"][0] for rid, net in nets.items()}
    tables = {r["id"]: r["properties"] for r in kind("routeTables")}
    nics = {r["name"].split("-")[-1]: r for r in kind("networkInterfaces")}
    via = {}
    for key, nic in nics.items():
        assert nic["properties"]["enableIPForwarding"]
        config, = nic["properties"]["ipConfigurations"]
        assert keys[config["properties"]["subnet"]["id"].split("/subnets/")[0]] == key
        assert "publicIPAddress" not in config["properties"]
        via[config["properties"]["privateIPAddress"]] = key
    attached = {}
    for rid, net in nets.items():
        props, = net["properties"]["subnets"]
        if keys[rid] in nics:
            assert props["properties"]["natGateway"]["id"] in [r["id"] for r in kind("natGateways")]
        else:
            attached[keys[rid]] = tables[props["properties"]["routeTable"]["id"]]
    peers = {(keys[r["id"].split("/virtualNetworkPeerings/")[0]], keys[r["properties"]["remoteVirtualNetwork"]["id"]])
             for r in kind("virtualNetworkPeerings") if r["properties"]["allowForwardedTraffic"] and r["properties"]["allowVirtualNetworkAccess"]}
    assert len(peers) == 8
    conns = {keys[r["properties"]["remoteVirtualNetwork"]["id"]]: r for r in kind("hubVirtualNetworkConnections")}
    by_id = {r["id"]: key for key, r in conns.items()}
    assert set(conns) == {"otTransit", "itTransit", "itA", "itB"}
    hub_tables = {r["id"]: r["properties"] for r in kind("hubRouteTables")}
    default, = [i for i in hub_tables if i.endswith("/defaultRouteTable")]
    performance, = [i for i in hub_tables if i.endswith("/performance")]
    routes = {i: {} for i in hub_tables}
    for tid, table in hub_tables.items():
        for route in table["routes"]:
            for prefix in route["destinations"]:
                target = conns[by_id[route["nextHop"]]]
                static, = target["properties"]["routingConfiguration"]["vnetRoutes"]["staticRoutes"]
                assert prefix in static["addressPrefixes"] and route["nextHopType"] == "ResourceId"
                routes[tid][prefix] = via[static["nextHopIpAddress"]]
    for key, conn in conns.items():
        cfg = conn["properties"]["routingConfiguration"]
        assert cfg["associatedRouteTable"]["id"] == (default if key == "otTransit" else performance)
        assert cfg["propagatedRouteTables"] == {"ids": [{"id": default}], "labels": []}
        routes[default][prefixes[key]] = key
    branch = kind("expressRouteConnections")
    assert len(branch) == len(kind("expressRouteGateways")) == int(has_branch)
    if has_branch:
        props = branch[0]["properties"]
        assert props["expressRouteCircuitPeering"]["id"] == PEER
        assert props["routingConfiguration"]["associatedRouteTable"]["id"] == default
        advertised = props["routingConfiguration"]["propagatedRouteTables"]["ids"]
        assert {r["id"] for r in advertised} == {default, performance}
        # The external branch advertises this fixture prefix through its existing private peering.
        for t in advertised:
            routes[t["id"]]["172.22.1.0/24"] = "branch"
    for vm in kind("virtualMachines"):
        p = vm["properties"]
        key = vm["name"].split("-")[-1]
        assert p["networkProfile"]["networkInterfaces"][0]["id"] == nics[key]["id"]
        assert base64.b64decode(p["osProfile"]["customData"]).decode().splitlines() == (ROOT / "appliance.cloud-config").read_text().splitlines()
        assert p["osProfile"]["linuxConfiguration"]["disablePasswordAuthentication"]
    assert len(kind("virtualMachines")) == len(kind("diagnosticSettings")) == 2

    hosts = {key: str(ip_network(prefixes[key]).network_address + 10) for key in attached}
    hosts.update(branch="172.22.1.10", internet="198.51.100.8")

    def lookup(table, dest):
        matches = [(ip_network(cidr).prefixlen, target) for cidr, target in table.items() if ip_address(hosts[dest]) in ip_network(cidr)]
        return max(matches)[1] if matches else None

    def trace(src, dst):
        path = [src]
        while path[-1] != dst:
            current = path[-1]
            if current == "hub":
                previous = path[-2]
                table = default if previous == "branch" else conns[previous]["properties"]["routingConfiguration"]["associatedRouteTable"]["id"]
                target = lookup(routes[table], dst)
            elif current in nics:
                target = dst if (current, dst) in peers or dst == "internet" else "hub"
            elif current == "branch":
                target = "hub"
            else:
                prop = attached[current]
                candidates = {r["properties"]["addressPrefix"]: via[r["properties"]["nextHopIpAddress"]] for r in prop["routes"]}
                if not prop["disableBgpRoutePropagation"]:
                    learned = conns[current]["properties"]["routingConfiguration"]["associatedRouteTable"]["id"]
                    for cidr in routes[learned]:
                        candidates.setdefault(cidr, "hub")
                target = lookup(candidates, dst)
            assert target and target not in path, (src, dst, path, target)
            path.append(target)
        return path

    expectations = {
        ("otA", "otB"): ["otTransit"],
        ("itA", "itB"): ["itTransit"],
        ("otA", "itA"): ["otTransit", "hub"],
        ("itA", "otB"): ["hub", "otTransit"],
        ("otA", "internet"): ["otTransit"],
        ("itA", "internet"): ["itTransit"],
    }
    if has_branch:
        expectations.update({("branch", "otA"): ["hub", "otTransit"], ("branch", "itA"): ["hub"]})
    cases = {}
    for (src, dest), hops in expectations.items():
        assert trace(src, dest) == [src, *hops, dest]
        if dest != "internet":
            assert trace(dest, src) == [dest, *reversed(hops), src]
            cases[src, dest] = trace(src, dest)
            cases[dest, src] = trace(dest, src)
    return hosts, cases


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--packet-test", action="store_true", help="Run the graph's branch and VNet paths on isolated Linux Docker networks.")
    parser.add_argument("--image", default="department-routing-nva:local")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as scratch:
        work = Path(scratch)
        verify(snapshot(args.bicep, work, ""), False)
        hosts, paths = verify(snapshot(args.bicep, work, PEER), True)
        snapshot(args.bicep, work, "MicrosoftPeering", reject=True)
        print("Validated two complete hub configurations, route propagation, NVA peering, explicit branch connectivity and symmetric paths.")
        if args.packet_test:
            from exercise_packets import exercise
            exercise(work, hosts, paths, args.image)


if __name__ == "__main__":
    main()
