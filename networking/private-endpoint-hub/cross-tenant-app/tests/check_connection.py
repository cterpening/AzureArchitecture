"""Evaluate independent tenant deployments and the exact approval state that gates consumer DNS."""
import argparse
from copy import deepcopy
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PROVIDER = ("00000000-0000-0000-0000-000000000022", "00000000-0000-0000-0000-000000000002")
CONSUMER = ("00000000-0000-0000-0000-000000000011", "00000000-0000-0000-0000-000000000001")


def snapshot(cli, work, template, tenant, name, extra, rejected=None):
    (work / "case.json").write_text(json.dumps(template), encoding="utf-8")
    key = (ROOT.parents[2] / "scripts/fixtures/terraform-test.pub").read_text().strip()
    inputs = {"name": name, "sshPublicKey": key, **extra}
    params = work / "case.bicepparam"
    params.write_text("using './case.json'\n" + "".join(
        f"param {k} = json('{json.dumps(v)}')\n" for k, v in inputs.items()), encoding="utf-8")
    result = subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--tenant-id", tenant[0],
                             "--subscription-id", tenant[1], "--location", "eastus2", "--resource-group", name],
                            capture_output=True, text=True)
    if rejected:
        assert result.returncode and rejected in result.stdout + result.stderr, result.stdout + result.stderr
        return
    assert result.returncode == 0, result.stdout + result.stderr
    return json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]


def kind(graph, k):
    return [r for r in graph if r["type"].split("/")[-1].lower() == k.lower()]


def validate_local(graph, tenant):
    assert all(r["id"].lower().startswith(f"/subscriptions/{tenant[1]}/") for r in graph)
    local, = kind(graph, "privateEndpoints")
    zone, = kind(graph, "privateDnsZones")
    vnet, = kind(graph, "virtualNetworks")
    link, = kind(graph, "virtualNetworkLinks")
    nic, = kind(graph, "networkInterfaces")
    vm, = kind(graph, "virtualMachines")
    assert zone["name"] == "privatelink.azurewebsites.net" and link["id"].startswith(zone["id"])
    assert link["properties"]["virtualNetwork"]["id"] == vnet["id"] and not link["properties"]["registrationEnabled"]
    p = local["properties"]
    assert p["subnet"]["id"] == vnet["id"] + "/subnets/endpoint"
    assert p["ipConfigurations"][0]["properties"] == {"groupId": "sites", "memberName": "sites", "privateIPAddress": "10.64.1.10"}
    assert nic["properties"]["ipConfigurations"][0]["properties"]["subnet"]["id"] == vnet["id"] + "/subnets/client"
    assert vm["properties"]["networkProfile"]["networkInterfaces"][0]["id"] == nic["id"]
    assert not kind(graph, "virtualNetworkPeerings") and not kind(graph, "virtualNetworkGateways")
    return local, zone


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--traffic-test", action="store_true")
    parser.add_argument("--openssl", default="openssl")
    parser.add_argument("--node", default="node")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as scratch:
        work = Path(scratch)
        compiled = work / "original.json"
        subprocess.run([args.bicep, "build", str(ROOT / "bicep/main.bicep"), "--outfile", str(compiled)], check=True)
        template = json.loads(compiled.read_text(encoding="utf-8-sig"))
        owner = snapshot(args.bicep, work, template, PROVIDER, "provider", {})
        local, zone = validate_local(owner, PROVIDER)
        site, = kind(owner, "sites")
        assert site["properties"]["httpsOnly"] and site["properties"]["publicNetworkAccess"] == "Disabled"
        lp = local["properties"]
        assert lp["privateLinkServiceConnections"][0]["properties"]["privateLinkServiceId"] == site["id"] and not lp["manualPrivateLinkServiceConnections"]
        zg, = kind(owner, "privateDnsZoneGroups")
        assert zg["id"].startswith(local["id"]) and zg["properties"]["privateDnsZoneConfigs"][0]["properties"]["privateDnsZoneId"] == zone["id"]
        hostname = site["name"] + ".azurewebsites.net"
        info = dict(tenant_id=PROVIDER[0], site_id=site["id"], hostname=hostname, request_message="Consumer test request C-42")
        consumer = snapshot(args.bicep, work, template, CONSUMER, "consumer", {"providerApp": info})
        endpoint, local_zone = validate_local(consumer, CONSUMER)
        assert not kind(consumer, "sites") and not kind(consumer, "privateDnsZoneGroups") and not kind(consumer, "A")
        p = endpoint["properties"]
        connection, = p["manualPrivateLinkServiceConnections"]
        assert not p["privateLinkServiceConnections"]
        assert connection["properties"] == {"privateLinkServiceId": site["id"], "groupIds": ["sites"], "requestMessage": info["request_message"]}
        snapshot(args.bicep, work, template, PROVIDER, "consumer", {"providerApp": info}, "distinct consumer tenant")
        # Only the provider service can populate this resource response. The unmodified template above
        # sends a manual request, and its record must read the returned endpoint state at deployment time.
        arm = template["resources"]
        assert "reference('pe').manualPrivateLinkServiceConnections" in arm["record"]["properties"]["aRecords"][0]["ipv4Address"]
        for state, match, group in [("Approved", True, "sites"), ("Pending", True, "sites"), ("Rejected", True, "sites"),
                                    ("Disconnected", True, "sites"), ("Approved", False, "sites"), ("Approved", True, "wrong")]:
            observed = deepcopy(template)
            reply = deepcopy(connection)
            reply["properties"]["privateLinkServiceConnectionState"] = {"status": state}
            reply["properties"]["groupIds"] = [group]
            if not match:
                reply["properties"]["privateLinkServiceId"] += "-other"
            observed["resources"]["pe"]["properties"]["manualPrivateLinkServiceConnections"] = [reply]
            valid = state == "Approved" and match and group == "sites"
            graph = snapshot(args.bicep, work, observed, CONSUMER, "consumer",
                             {"providerApp": info, "consumerDnsRecord": site["name"]}, None if valid else "observed Approved")
            if valid:
                record, = kind(graph, "A")
                assert record["id"].startswith(local_zone["id"] + "/A/") and record["name"].endswith(site["name"])
                assert record["properties"]["aRecords"] == [{"ipv4Address": "10.64.1.10"}]
        print("Verified separate tenant scopes, local and remote Private Link requests, and exact-match approval gating for consumer DNS.")
        if args.traffic_test:
            from exercise_traffic import exercise
            exercise(work, args.openssl, args.node, hostname)


if __name__ == "__main__":
    main()
