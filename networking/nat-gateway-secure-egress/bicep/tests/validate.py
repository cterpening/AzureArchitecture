"""Check both network deployment modes and rejected VM inputs using Bicep snapshots."""
import argparse
import json
from pathlib import Path
import secrets
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
CLI = "bicep"


def snapshot(parameters):
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        shutil.copyfile(ROOT / "main.bicep", work / "main.bicep")
        params = work / "case.bicepparam"
        params.write_text("using './main.bicep'\n" + parameters, encoding="utf-8")
        process = subprocess.run([CLI, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                        "--resource-group", "rg-test", "--subscription-id", "00000000-0000-0000-0000-000000000001"],
                       text=True, capture_output=True)
        if process.returncode:
            return [], [process.stderr]
        data = json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))
        return data["predictedResources"], data["diagnostics"]


class PrivateVmTests(unittest.TestCase):
    def test_network_only_and_storage_names(self):
        resources, errors = snapshot("param projectName = 'abcdefghijkl'\n")
        self.assertFalse(errors, errors)
        types = [r["type"] for r in resources]
        self.assertFalse(any(t.startswith("Microsoft.Compute/") or t.endswith("/networkInterfaces") for t in types))
        self.assertNotIn("Microsoft.Insights/diagnosticSettings", types)
        vnet = next(r for r in resources if r["type"].endswith("/virtualNetworks"))
        subnets = {s["name"]: s["properties"] for s in vnet["properties"]["subnets"]}
        self.assertEqual(subnets["AzureBastionSubnet"]["addressPrefix"], "10.0.255.0/26")
        self.assertIn("natGateway", subnets["snet-workload"])
        storage = next(r for r in resources if r["type"].endswith("/storageAccounts"))
        self.assertRegex(storage["name"], r"^[a-z0-9]{3,24}$")

    def test_punctuation_in_storage_name_and_disabled_session_logs(self):
        credential = "Az!" + secrets.token_hex(20)
        resources, errors = snapshot("param projectName = 'vm-lab'\nparam resourceSuffix = 'ab-c'\n"
                                     "param enableWindowsVm = true\nparam enableWindowsAccessLogs = false\n"
                                     f"param windowsAdminPassword = '{credential}'\n")
        self.assertFalse(errors, errors)
        by_type = {r["type"]: r for r in resources}
        self.assertIn("Microsoft.Compute/virtualMachines", by_type)
        self.assertNotIn("Microsoft.Insights/diagnosticSettings", by_type)
        self.assertRegex(by_type["Microsoft.Storage/storageAccounts"]["name"], r"^[a-z0-9]{3,24}$")

    def test_windows_server(self):
        credential = "Az!" + secrets.token_hex(20)
        resources, errors = snapshot("param projectName = 'vmtest'\nparam resourceSuffix = 'abc123'\n"
                                     "param enableWindowsVm = true\nparam bastionSubnetPrefix = '10.0.254.0/26'\n"
                                     "param windowsImageVersion = '1.2.3'\n"
                                     f"param windowsAdminPassword = '{credential}'\n")
        self.assertFalse(errors, errors)
        by_type = {r["type"]: r for r in resources}
        audit = by_type["Microsoft.Insights/diagnosticSettings"]
        self.assertTrue(audit["id"].startswith(by_type["Microsoft.Network/bastionHosts"]["id"] + "/providers/"))
        self.assertEqual(audit["properties"]["workspaceId"], by_type["Microsoft.OperationalInsights/workspaces"]["id"])
        self.assertEqual(audit["properties"]["logs"], [{"category": "BastionAuditLogs", "enabled": True}])
        vm = by_type["Microsoft.Compute/virtualMachines"]
        props = vm["properties"]
        self.assertEqual(props["securityProfile"], {"securityType": "TrustedLaunch", "uefiSettings": {"secureBootEnabled": True, "vTpmEnabled": True}})
        self.assertEqual(vm["identity"]["type"], "SystemAssigned")
        self.assertEqual(props["diagnosticsProfile"]["bootDiagnostics"], {"enabled": True})
        self.assertEqual(props["storageProfile"]["imageReference"]["sku"], "2025-datacenter-azure-edition")
        self.assertEqual(props["storageProfile"]["imageReference"]["version"], "1.2.3")
        disk = by_type["Microsoft.Compute/disks"]
        self.assertEqual(disk["properties"]["diskSizeGB"], 32)
        self.assertEqual(disk["zones"], vm["zones"])
        attachment, = props["storageProfile"]["dataDisks"]
        self.assertEqual(attachment["lun"], 0)
        self.assertTrue(attachment["managedDisk"]["id"].endswith("/" + disk["name"]))
        nic = by_type["Microsoft.Network/networkInterfaces"]
        self.assertTrue(props["networkProfile"]["networkInterfaces"][0]["id"].endswith("/" + nic["name"]))
        ip = nic["properties"]["ipConfigurations"][0]["properties"]
        self.assertNotIn("publicIPAddress", ip)
        self.assertTrue(ip["subnet"]["id"].endswith("/subnets/snet-workload"))
        nsg = next(r for r in resources if r["type"].endswith("/networkSecurityGroups") and
                   nic["properties"]["networkSecurityGroup"]["id"].endswith("/" + r["name"]))
        allow, deny = sorted((r["properties"] for r in nsg["properties"]["securityRules"]), key=lambda r: r["priority"])
        self.assertEqual((allow["sourceAddressPrefix"], allow["destinationPortRange"], allow["access"], allow["protocol"]),
                         ("10.0.254.0/26", "3389", "Allow", "Tcp"))
        self.assertEqual((deny["sourceAddressPrefix"], deny["destinationPortRange"], deny["access"]), ("*", "*", "Deny"))
        self.assertEqual(by_type["Microsoft.Storage/storageAccounts"]["name"], "stflowvmtestabc123")

    def test_missing_and_short_password(self):
        base = "param projectName = 'vmtest'\nparam enableWindowsVm = true\n"
        _, missing = snapshot(base)
        self.assertIn("administrator password", str(missing))
        _, short = snapshot(base + "param windowsAdminPassword = 'short'\n")
        self.assertRegex(str(short), "BCP[0-9]+:.*length|minimum length")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    CLI = parser.parse_args().bicep
    unittest.main(argv=[__file__])
