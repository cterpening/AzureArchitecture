"""Evaluate both DNS views including the resource group containing the delegated public zone."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"


def snapshot(work, cli, option=None, invalid=False, extra=None):
    inputs = {"projectName": "dns", "resourceSuffix": "demo"}
    inputs.update(extra or {})
    if option is not None:
        inputs["splitDns"] = option
    (work / "inputs.json").write_text(json.dumps(inputs), encoding="utf-8")
    params = work / "test.bicepparam"
    params.write_text("using './main.bicep'\n" + "".join(
        f"param {name} = loadJsonContent('./inputs.json').{name}\n" for name in inputs), encoding="utf-8")
    out = work / "test.snapshot.json"
    out.unlink(missing_ok=True)
    proc = subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--subscription-id", SUB,
                           "--resource-group", "rg-resolver", "--location", "eastus2"], capture_output=True, text=True)
    report = json.loads(out.read_text(encoding="utf-8-sig")) if out.exists() else {}
    if invalid:
        assert "Invalid split DNS" in (str(report.get("diagnostics")) + proc.stderr)
        return
    assert proc.returncode == 0 and not report["diagnostics"], (proc.stderr, report.get("diagnostics"))
    return {r["id"].lower(): r for r in report["predictedResources"]}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        for source in ROOT.glob("*.bicep"):
            shutil.copy(source, work)
        defaults = snapshot(work, cli)
        assert not any("/dnszones/" in key or "/privatednszones/" in key for key in defaults)
        option = {"publicZoneName": "example.org", "publicZoneResourceGroup": "rg-public-dns", "recordLabel": "orders",
                  "frontDoorHostname": "edge-123.z01.azurefd.net", "gatewayPrivateIpv4": "172.20.10.8"}
        resources = snapshot(work, cli, option)
        groups = f"/subscriptions/{SUB}/resourcegroups"
        public = resources[groups + "/rg-public-dns/providers/microsoft.network/dnszones/example.org/cname/orders"]
        assert public["properties"] == {"TTL": 300, "CNAMERecord": {"cname": option["frontDoorHostname"]}}
        zone = groups + "/rg-resolver/providers/microsoft.network/privatednszones/orders.example.org"
        assert resources[zone + "/a/@"]["properties"] == {"ttl": 300, "aRecords": [{"ipv4Address": "172.20.10.8"}]}
        link = resources[zone + "/virtualnetworklinks/resolver-hub"]["properties"]
        vnet, = [r for r in resources.values() if r["type"].lower() == "microsoft.network/virtualnetworks"]
        assert link["registrationEnabled"] is False and link["virtualNetwork"]["id"] == vnet["id"]
        workload = f"/subscriptions/{SUB}/resourceGroups/apps/providers/Microsoft.Network/virtualNetworks/workload"
        resources = snapshot(work, cli, extra={
            "hybridDns": {"zoneName": "az.example", "recordName": "db", "ipv4Address": "10.20.2.4", "workloadVnetId": workload},
            "forwardingDomain": "corp.example.", "onPremDnsServers": ["192.168.10.8", "192.168.10.9"],
        })
        zone = groups + "/rg-resolver/providers/microsoft.network/privatednszones/az.example"
        assert resources[zone + "/a/db"]["properties"]["aRecords"] == [{"ipv4Address": "10.20.2.4"}]
        for name, expected in (("resolver", vnet["id"]), ("workload", workload)):
            link = resources[zone + "/virtualnetworklinks/" + name]["properties"]
            assert link["registrationEnabled"] is False and link["virtualNetwork"]["id"] == expected
        ruleset = groups + "/rg-resolver/providers/microsoft.network/dnsforwardingrulesets/fwdruleset-demo"
        assert resources[ruleset + "/virtualnetworklinks/vnetlink-workload"]["properties"]["virtualNetwork"]["id"] == workload
        rule = resources[ruleset + "/forwardingrules/rule-onprem-domain"]["properties"]
        assert rule["domainName"] == "corp.example." and rule["forwardingRuleState"] == "Enabled"
        assert rule["targetDnsServers"] == [{"ipAddress": ip, "port": 53} for ip in ("192.168.10.8", "192.168.10.9")]
        for change in ({"gatewayPrivateIpv4": "172.32.0.1"}, {"frontDoorHostname": "edge.example.org"},
                       {"recordLabel": "not.a.label"}):
            snapshot(work, cli, {**option, **change}, invalid=True)
    print("Verified default, enabled hybrid forwarding and three invalid split DNS configurations.")


if __name__ == "__main__":
    main()
