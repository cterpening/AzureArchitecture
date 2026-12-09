"""Check the evaluated module dependencies and private management path in Bicep snapshots."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"


def plan(cli, work, config, failure=False):
    (work / "config.json").write_text(json.dumps(config), encoding="utf-8")
    params = work / "case.bicepparam"
    params.write_text("using './main.bicep'\n" + "".join(
        f"param {name} = loadJsonContent('./config.json').{name}\n" for name in config), encoding="utf-8")
    snapshot = work / "case.snapshot.json"
    snapshot.unlink(missing_ok=True)
    proc = subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "rg-sandbox",
                           "--location", "eastus2", "--subscription-id", SUB], capture_output=True, text=True)
    data = json.loads(snapshot.read_text(encoding="utf-8-sig")) if snapshot.exists() else {}
    if failure:
        diagnostic = str(data.get("diagnostics", [])) + proc.stderr
        assert "Invalid sandbox" in diagnostic, diagnostic
        return
    assert proc.returncode == 0 and not proc.stderr, proc.stderr
    assert not data["diagnostics"], data["diagnostics"]
    return data["predictedResources"]


def check_network(resources, shared_prefix, app_prefix, host, jump):
    networks = {r["name"]: r for r in resources if r["type"].endswith("/virtualNetworks")}
    shared = networks["vnet-sanddev-shared"]
    props = shared["properties"]
    assert props["addressSpace"]["addressPrefixes"] == [shared_prefix + ".0.0/16"]
    bastion_subnet, = props["subnets"]
    assert bastion_subnet["name"] == "AzureBastionSubnet"
    assert bastion_subnet["properties"]["addressPrefix"] == shared_prefix + ".0.0/26"
    ns = [r for r in resources if r["type"].endswith("/networkSecurityGroups")]
    peerings = [r for r in resources if r["type"].endswith("/virtualNetworkPeerings")]
    if app_prefix is None:
        assert len(networks) == 1 and not ns and not peerings
    else:
        app = networks["vnet-sanddev-app"]
        assert app["properties"]["addressSpace"]["addressPrefixes"] == [app_prefix + ".0.0/16"]
        subnet = app["properties"]["subnets"][0]["properties"]
        assert subnet["addressPrefix"] == app_prefix + ".1.0/24" and subnet["defaultOutboundAccess"] is False
        assert subnet["networkSecurityGroup"]["id"] == ns[0]["id"]
        assert {(p["id"].split("/virtualNetworkPeerings/")[0], p["properties"]["remoteVirtualNetwork"]["id"])
                for p in peerings} == {(shared["id"], app["id"]), (app["id"], shared["id"])}
        for peering in peerings:
            props = peering["properties"]
            assert props["allowVirtualNetworkAccess"] and not any(
                props[k] for k in ("allowGatewayTransit", "allowForwardedTraffic", "useRemoteGateways"))
        rules = {r["name"]:r["properties"] for r in ns[0]["properties"]["securityRules"]}
        deny = rules.pop("deny-other-inbound")
        assert deny["access"] == "Deny" and deny["priority"] == 200 and deny["sourceAddressPrefix"] == "*"
        if host:
            ssh = rules.pop("bastion-ssh")
            assert (ssh["direction"], ssh["access"], ssh["protocol"], ssh["destinationPortRange"], ssh["priority"]) == (
                "Inbound", "Allow", "Tcp", "22", 100)
            assert (ssh["sourceAddressPrefix"], ssh["destinationAddressPrefix"]) == (
                shared_prefix + ".0.0/26", app_prefix + ".1.0/24")
        assert not rules
    types = {r["type"] for r in resources}
    for kind, present in (("bastionHosts",host), ("publicIPAddresses",host), ("networkInterfaces",jump), ("virtualMachines",jump)):
        assert any(t.endswith("/" + kind) for t in types) == present


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        shutil.copy(ROOT / "main.bicep", work)
        compiled = subprocess.run([cli, "build", str(work/"main.bicep"), "--stdout"], capture_output=True, text=True, check=True)
        assert not compiled.stderr, compiled.stderr
        model = json.loads(compiled.stdout)["resources"]
        all_entries = model.values() if isinstance(model, dict) else model
        peers = [r for r in all_entries if r["type"].endswith("/virtualNetworkPeerings")]
        assert len(peers) == 2 and any(any("outbound" in x or "shared-to-app" in x for x in p.get("dependsOn", [])) for p in peers)
        shutil.copy(ROOT / "network-only.bicepparam", work)
        subprocess.run([cli, "build-params", str(work/"network-only.bicepparam"), "--outfile", str(work/"example.json")], check=True)

        minimal = plan(cli, work, {})
        check_network(minimal, "10.1", None, False, False)
        net = plan(cli, work, {"networkSlot":63, "enableMonitoring":False, "modules":{"applicationNetwork":True}})
        check_network(net, "10.253", "10.254", False, False)
        assert not any(x["type"].endswith("/diagnosticSettings") for x in net)
        management = {"applicationNetwork":True, "bastion":True}
        staged = plan(cli, work, {"modules":management})
        check_network(staged, "10.1", "10.2", True, False)

        key = (ROOT.parent / "tests/fixture.pub").read_text().strip()
        full = {**management, "linuxJumpbox":True, "sshPublicKey":key, "operatorGroupId":SUB}
        resources = plan(cli, work, {"modules":full})
        check_network(resources, "10.1", "10.2", True, True)
        by_name = {r["name"]:r for r in resources}
        nic, vm, bastion = (by_name[n] for n in ("nic-sanddev-linux","vm-sanddev-linux","bas-sanddev"))
        assert "publicIPAddress" not in nic["properties"]["ipConfigurations"][0]["properties"]
        assert vm["properties"]["networkProfile"]["networkInterfaces"][0]["id"] == nic["id"]
        props = vm["properties"]
        assert props["osProfile"]["linuxConfiguration"] == {
            "disablePasswordAuthentication":True, "ssh":{"publicKeys":[{"path":"/home/sandboxops/.ssh/authorized_keys","keyData":key}]}}
        assert props["securityProfile"]["securityType"] == "TrustedLaunch" and all(props["securityProfile"]["uefiSettings"].values())
        assert vm["identity"]["type"] == "SystemAssigned" and props["storageProfile"]["imageReference"]["offer"] == "ubuntu-24_04-lts"
        assert bastion["sku"]["name"] == "Standard" and bastion["properties"]["enableTunneling"]
        assert bastion["properties"]["ipConfigurations"][0]["properties"]["publicIPAddress"]["id"] == by_name["pip-sanddev-bastion"]["id"]
        grants = [r for r in resources if r["type"].endswith("/roleAssignments")]
        assert {g["id"].split("/providers/Microsoft.Authorization")[0] for g in grants} == {
            vm["id"], nic["id"], bastion["id"], by_name["vnet-sanddev-app"]["id"]}, [g["id"] for g in grants]
        assert all(g["properties"]["principalType"] == "Group" and g["properties"]["principalId"] == SUB and
                   g["properties"]["roleDefinitionId"].endswith('/acdd72a7-3385-48ef-bd42-f606fba81ae7') for g in grants)
        audits = [r for r in resources if r["type"].endswith("/diagnosticSettings")]
        assert {r['properties']['logs'][0]['category'] for r in audits} == {"VMProtectionAlerts", "BastionAuditLogs"}
        assert not any(r["type"].endswith(("/natGateways", "/disks")) for r in resources)
        workload = plan(cli, work, {"modules":{**full, "linuxWorkload":True}})
        by_name = {r["name"]: r for r in workload}
        egress, nat, disk = (by_name[n] for n in ("pip-sanddev-egress", "nat-sanddev", "disk-sanddev-data"))
        subnet = by_name["vnet-sanddev-app"]["properties"]["subnets"][0]["properties"]
        assert subnet["natGateway"]["id"] == nat["id"] and subnet["defaultOutboundAccess"] is False
        assert nat["properties"]["publicIpAddresses"] == [{"id":egress["id"]}]
        assert egress["properties"]["publicIPAllocationMethod"] == "Static" and egress["sku"]["name"] == "Standard"
        nic_properties = by_name["nic-sanddev-linux"]["properties"]["ipConfigurations"][0]["properties"]
        assert "publicIPAddress" not in nic_properties
        attachment, = by_name["vm-sanddev-linux"]["properties"]["storageProfile"]["dataDisks"]
        assert (attachment["managedDisk"]["id"], attachment["lun"], attachment["deleteOption"]) == (disk["id"], 0, "Detach")
        assert disk["properties"]["diskSizeGB"] == 32 and disk["sku"]["name"] == "Premium_LRS"
        for invalid in ({"bastion":True}, {"linuxJumpbox":True, "sshPublicKey":key},
                        {**management, "linuxJumpbox":True, "sshPublicKey":"password"}, {"operatorGroupId":SUB},
                        {"linuxWorkload":True}):
            plan(cli, work, {"modules":invalid}, failure=True)
    print("Verified five sandbox configurations, five invalid module selections and the Bicep parameter sample.")


if __name__ == "__main__":
    main()
