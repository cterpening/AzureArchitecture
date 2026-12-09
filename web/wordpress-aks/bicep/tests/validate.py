"""Evaluate the checked-in Bicep sample and its existing-DNS/HA variation offline."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"


class Infrastructure(unittest.TestCase):
    cli = "bicep"

    def snapshot(self, overrides=""):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            for source in ROOT.glob("*.bicep*"):
                shutil.copyfile(source, work / source.name)
            sample = work / "main.bicepparam"
            with sample.open("a", encoding="utf-8") as stream:
                stream.write("\n" + overrides)
            subprocess.run([self.cli, "snapshot", str(sample), "--mode", "overwrite", "--resource-group", "rg-site",
                            "--location", "eastus", "--subscription-id", SUB], check=True)
            result = json.loads(sample.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            self.assertEqual(result["diagnostics"], [])
            return result

    def test_default(self):
        result = self.snapshot()
        resources = result["predictedResources"]
        by_type = {r["type"]: r for r in resources}
        server = by_type["Microsoft.DBforMySQL/flexibleServers"]
        self.assertEqual(server["properties"]["network"]["publicNetworkAccess"], "Disabled")
        self.assertEqual(server["properties"]["version"], "8.4")
        self.assertEqual(server["properties"]["highAvailability"]["mode"], "Disabled")
        self.assertEqual(server["tags"]["ManagedBy"], "Bicep")
        self.assertNotIn("Microsoft.Insights/diagnosticSettings", by_type)
        endpoint = by_type["Microsoft.Network/privateEndpoints"]["properties"]["privateLinkServiceConnections"][0]
        self.assertEqual(endpoint["properties"]["privateLinkServiceId"], server["id"])
        self.assertEqual(endpoint["properties"]["groupIds"], ["mysqlServer"])
        self.assertIn("Microsoft.Network/privateDnsZones/virtualNetworkLinks", by_type)
        binding = by_type["Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials"]["properties"]
        self.assertEqual(binding["subject"], "system:serviceaccount:wordpress:wordpress")
        self.assertEqual(binding["audiences"], ["api://AzureADTokenExchange"])
        grants = [r for r in resources if r["type"] == "Microsoft.Authorization/roleAssignments"]
        self.assertEqual(len(grants), 2)
        self.assertTrue(all("/secrets/wordpress-" in r["id"] for r in grants))
        # Resource properties remain runtime references in offline evaluator output.
        for key in ("clientId", "tenantId", "mysqlHost", "vaultName"):
            self.assertIn(key, result["outputs"]["workload"])

    def test_reuse_zone_and_enable_standby(self):
        zone = f"/subscriptions/{SUB}/resourceGroups/shared/providers/Microsoft.Network/privateDnsZones/privatelink.mysql.database.azure.com"
        workspace = f"/subscriptions/{SUB}/resourceGroups/rg-logs/providers/Microsoft.OperationalInsights/workspaces/test"
        result = self.snapshot(f"param existingMysqlDnsZoneId = '{zone}'\nparam logAnalyticsWorkspaceId = '{workspace}'\n"
                               "param backupRetentionDays = 14\nparam enableDatabaseHa = true\n")
        resources = {r["type"]: r for r in result["predictedResources"]}
        self.assertNotIn("Microsoft.Network/privateDnsZones", resources)
        self.assertNotIn("Microsoft.Network/privateDnsZones/virtualNetworkLinks", resources)
        config = resources["Microsoft.Network/privateEndpoints/privateDnsZoneGroups"]["properties"]["privateDnsZoneConfigs"]
        self.assertEqual(config[0]["properties"]["privateDnsZoneId"], zone)
        server = resources["Microsoft.DBforMySQL/flexibleServers"]["properties"]
        self.assertEqual(server["highAvailability"]["mode"], "SameZone")
        self.assertEqual(server["backup"]["backupRetentionDays"], 14)
        self.assertEqual(resources["Microsoft.Insights/diagnosticSettings"]["properties"]["workspaceId"], workspace)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args, extra = parser.parse_known_args()
    Infrastructure.cli = args.bicep
    unittest.main(argv=[__file__, *extra])
