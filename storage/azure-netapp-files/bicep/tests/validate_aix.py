"""Snapshot the application reader and restricted archive in both starter variants."""
import argparse
import json
import subprocess

from database_snapshot import entry_directory

PROFILE = """using './main.bicep'
param aixCaseReader = {
  appSubnetId: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/application/subnets/clients'
  readerIPv4: '10.40.2.5'
  importerIPv4: '10.40.2.8'
  sshPublicKey: 'ssh-rsa fixture'
  imageVersion: '9.0.2022090613'
}"""


def check(cli, variant):
    with entry_directory(variant) as work:
        for mode, text in (("default", "using './main.bicep'"), ("enabled", PROFILE),
                           ("bootstrap", PROFILE.replace("  imageVersion:", "  bootstrapImporterRoot: true\n  imageVersion:")),
                           ("same_hosts", PROFILE.replace("10.40.2.8", "10.40.2.5")),
                           ("unversioned", PROFILE.replace("9.0.2022090613", "latest"))):
            params = work / f"{mode}.bicepparam"
            params.write_text(text)
            result = subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "rg-test",
                                     "--subscription-id", "00000000-0000-0000-0000-000000000001"], capture_output=True, text=True)
            snapshot = params.with_suffix(".snapshot.json")
            plan = json.loads(snapshot.read_text(encoding="utf-8-sig")) if snapshot.exists() else {}
            if mode in ("same_hosts", "unversioned"):
                message = "distinct IPv4" if mode == "same_hosts" else "exact RHEL"
                assert message in str(plan.get("diagnostics")) + result.stderr, (mode, plan.get("diagnostics"), result.stderr)
                continue
            assert result.returncode == 0 and not plan["diagnostics"], (mode, result.stderr, plan.get("diagnostics"))
            by_name = {r["name"].split("/")[-1]: r for r in plan["predictedResources"]}
            names = {"case-reader", "case-documents", "nic-case-reader"}
            if mode == "default":
                assert not (names & by_name.keys())
                continue
            vm, nic, volume = [by_name[k] for k in ("case-reader", "nic-case-reader", "case-documents")]
            assert vm["identity"]["type"] == "SystemAssigned"
            props = vm["properties"]
            assert props["storageProfile"]["imageReference"] == {
                "publisher": "RedHat", "offer": "RHEL", "sku": "9-lvm-gen2", "version": "9.0.2022090613"}
            assert props["securityProfile"]["uefiSettings"] == {"secureBootEnabled": True, "vTpmEnabled": True}
            assert props["networkProfile"]["networkInterfaces"][0]["id"] == nic["id"]
            ip = nic["properties"]["ipConfigurations"][0]["properties"]
            assert ip["privateIPAddress"] == "10.40.2.5" and "publicIPAddress" not in ip
            write, read = volume["properties"]["exportPolicy"]["rules"]
            assert write["allowedClients"] == "10.40.2.8/32" and write["unixReadWrite"] and not write["unixReadOnly"]
            assert read["allowedClients"] == "10.40.2.5/32" and read["unixReadOnly"] and not read["unixReadWrite"]
            assert write["hasRootAccess"] == (mode == "bootstrap") and not read["hasRootAccess"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    for name in ("bicep", "AVM_Bicep"):
        check(parser.parse_args().bicep, name)
    print("Ten AIX reader Bicep snapshots passed.")
