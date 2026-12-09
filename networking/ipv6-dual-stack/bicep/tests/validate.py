"""Compile the Bicep entry and evaluate its deployment snapshots locally."""
import argparse
import base64
import ipaddress
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


STARTER = Path(__file__).resolve().parents[2]


def cli(binary, *args):
    result = subprocess.run([binary, *map(str, args)], capture_output=True, text=True)
    if result.returncode or "warning " in result.stderr.lower():
        raise RuntimeError(result.stderr or result.stdout)
    return result


def snapshot(binary, directory, name, params):
    parameter_file = directory / f"{name}.bicepparam"
    data = directory / f"{name}.json"
    data.write_text(json.dumps(params), encoding="utf-8")
    parameter_file.write_text(
        "using './main.bicep'\n" + "".join(
            f"param {key} = loadJsonContent('./{data.name}').{key}\n" for key in params
        ), encoding="utf-8"
    )
    cli(binary, "snapshot", parameter_file, "--mode", "overwrite", "--resource-group", "rg-tests",
        "--subscription-id", "00000000-0000-0000-0000-000000000001", "--location", "eastus")
    return json.loads((directory / f"{name}.snapshot.json").read_text(encoding="utf-8"))


def verify(plan, prefix, v4, v6, monitoring, with_probes, tags=None):
    assert not plan["diagnostics"], plan["diagnostics"]
    all_resources = plan["predictedResources"]
    resources = {r["name"]: r for r in all_resources}
    diagnostics = [r for r in all_resources if r["type"] == "Microsoft.Insights/diagnosticSettings"]
    assert len(diagnostics) == (4 if monitoring else 0)
    assert len(all_resources) == 6 + (5 if monitoring else 0) + (4 if with_probes else 0)
    parents = [ipaddress.ip_network(v4), ipaddress.ip_network(v6)]
    vn = [list(p.subnets(new_prefix=n))[:2] for p, n in zip(parents, (20, 56))]
    roles = ["hub", "spoke"]
    addresses = []
    prefixes = []
    for i in range(2):
        subnet = [next(vn[j][i].subnets(new_prefix=n)) for j, n in enumerate((24, 64))]
        prefixes.append([str(s) for s in subnet])
        addresses.append([str(s.network_address + 10) for s in subnet])
    for i, role in enumerate(roles):
        peer = roles[1 - i]
        net = resources[f"vnet-{prefix}-{role}"]
        nsg = resources[f"nsg-{prefix}-{role}"]
        subnet, = net["properties"]["subnets"]
        assert net["properties"]["addressSpace"]["addressPrefixes"] == [str(v[i]) for v in vn]
        assert subnet["properties"]["addressPrefixes"] == prefixes[i]
        assert subnet["properties"]["defaultOutboundAccess"] is False
        assert subnet["properties"]["networkSecurityGroup"]["id"] == nsg["id"]
        assert set(net["tags"]) >= {"Environment", "Workload", "ManagedBy", "Owner", "CostCenter", "DataClassification"}
        if tags:
            assert all(net["tags"][k] == v for k, v in tags.items())
        assert list(plan["outputs"]["subnetPrefixes"][role].values()) == prefixes[i]
        peer_link = resources[f"{net['name']}/{role}-to-{peer}"]["properties"]
        assert peer_link["remoteVirtualNetwork"]["id"] == resources[f"vnet-{prefix}-{peer}"]["id"]
        assert peer_link["allowVirtualNetworkAccess"] and not any(
            peer_link[k] for k in ("allowForwardedTraffic", "allowGatewayTransit", "useRemoteGateways")
        )
        rules = {r["name"]: r["properties"] for r in nsg["properties"]["securityRules"]}
        assert len(rules) == 3
        for j, family in enumerate(("ipv4", "ipv6")):
            rule = rules[f"allow-peer-ssh-{family}"]
            assert (rule["sourceAddressPrefix"], rule["destinationAddressPrefix"]) == (prefixes[1-i][j], prefixes[i][j])
            assert (rule["priority"], rule["direction"], rule["access"], rule["protocol"], rule["destinationPortRange"]) == (
                100 + 10*j, "Inbound", "Allow", "Tcp", "22")
        assert rules["deny-other-inbound"] == {
            "priority": 4000, "direction": "Inbound", "access": "Deny", "protocol": "*",
            "sourceAddressPrefix": "*", "destinationAddressPrefix": "*", "sourcePortRange": "*", "destinationPortRange": "*"
        }
        if monitoring:
            ws = resources[f"law-{prefix}"]
            for target, logs in ((net, {"VMProtectionAlerts"}), (nsg, {"NetworkSecurityGroupEvent", "NetworkSecurityGroupRuleCounter"})):
                ds, = [r for r in diagnostics if r["id"].startswith(target["id"] + "/providers/")]
                assert ds["properties"]["workspaceId"] == ws["id"]
                assert {l["category"] for l in ds["properties"]["logs"] if l["enabled"]} == logs
        if with_probes:
            nic = resources[f"nic-{prefix}-{role}"]
            assert resources[f"vm-{prefix}-{role}"]["identity"]["type"] == "SystemAssigned"
            vm = resources[f"vm-{prefix}-{role}"]["properties"]
            ips = [ip["properties"] for ip in nic["properties"]["ipConfigurations"]]
            assert len(ips) == 2
            for j, ip in enumerate(ips):
                assert ip["primary"] == (j == 0) and ip["privateIPAddressVersion"] == ["IPv4", "IPv6"][j]
                assert ip["privateIPAllocationMethod"] == "Static" and ip["privateIPAddress"] == addresses[i][j]
                assert ip["subnet"]["id"] == net["id"] + "/subnets/snet-workload" and "publicIPAddress" not in ip
            assert vm["networkProfile"]["networkInterfaces"][0]["id"] == nic["id"]
            assert vm["storageProfile"]["imageReference"]["sku"] == "13-gen2"
            assert vm["osProfile"]["linuxConfiguration"]["disablePasswordAuthentication"]
            assert vm["diagnosticsProfile"]["bootDiagnostics"]["enabled"]
            script = base64.b64decode(vm["osProfile"]["customData"]).decode()
            assert all(address in script for address in addresses[1-i]) and "@@PEER" not in script
            assert list(plan["outputs"]["probeAddresses"][role].values()) == addresses[i]
            assert plan["outputs"]["probeVmNames"][role] == f"vm-{prefix}-{role}"
        else:
            assert plan["outputs"]["probeVmNames"] == plan["outputs"]["probeAddresses"] == {}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        temp = Path(temp)
        shutil.copyfile(STARTER / "probe.py", temp / "probe.py")
        directory = temp / "bicep"
        directory.mkdir()
        shutil.copyfile(STARTER / "bicep/main.bicep", directory / "main.bicep")
        arm = directory / "main.json"
        cli(args.bicep, "build", directory / "main.bicep", "--outfile", arm)
        declarations = json.loads(arm.read_text())["resources"]
        assert "hubToSpoke" in declarations["spokeToHub"]["dependsOn"]
        assert "spokeToHub" in declarations["vms"]["dependsOn"]
        sample = json.loads((STARTER / "bicep/parameters.example.json").read_text())["parameters"]
        sample = {key: setting["value"] for key, setting in sample.items()}
        for name, params in (("defaults", {}), ("sample", sample)):
            plan = snapshot(args.bicep, directory, name, params)
            verify(plan, "dualstack-dev", "10.42.0.0/16", "fd42:617a:7572::/48", True, False, params.get("tags"))
            assert next(r for r in plan["predictedResources"] if r["type"].endswith("/workspaces"))["properties"]["retentionInDays"] == 30
        key = (STARTER.parents[1] / "scripts/fixtures/terraform-test.pub").read_text().strip()
        params = dict(projectName="labnet", environment="test", ipv4Cidr="172.27.0.0/16", ipv6Cidr="fd11:2233:4455::/48",
                      probeSshPublicKey=key, enableMonitoring=False, tags={"Owner": "lab"})
        verify(snapshot(args.bicep, directory, "private-probes", params), "labnet-test",
               params["ipv4Cidr"], params["ipv6Cidr"], False, True, params["tags"])
        # A syntactically valid template must still fail the structural check if a peering is wired to itself.
        spoke = next(r for r in plan["predictedResources"] if r["name"] == "vnet-dualstack-dev-spoke")
        link = next(r for r in plan["predictedResources"] if r["name"].endswith("/spoke-to-hub"))
        link["properties"]["remoteVirtualNetwork"]["id"] = spoke["id"]
        try:
            verify(plan, "dualstack-dev", "10.42.0.0/16", "fd42:617a:7572::/48", True, False)
        except (KeyError, AssertionError):
            pass
        else:
            raise AssertionError("Pointing a peering at itself did not break the contract")
    print("Bicep compilation, 3 evaluated snapshots and the self-peering negative control passed.")


if __name__ == "__main__":
    main()
