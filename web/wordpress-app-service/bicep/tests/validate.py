"""Evaluate both Bicep configurations offline and exercise the database bootstrap contract."""
import argparse
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import bootstrap_database


class Bootstrap(unittest.TestCase):
    def test_scope_and_secret_transport(self):
        password = secrets.token_hex(32)
        with patch.object(sys, "argv", ["bootstrap", "--host", "mysql.test", "--ssl-ca", "ca.pem"]), \
             patch.object(bootstrap_database, "getpass", side_effect=["mock-only", password]), \
             patch.object(bootstrap_database.subprocess, "run") as runner:
            bootstrap_database.main()
        call = runner.call_args
        self.assertNotIn(password, call.args[0])
        self.assertNotIn("mock-only", call.args[0])
        self.assertIn("--ssl-mode=VERIFY_IDENTITY", call.args[0])
        self.assertEqual(call.kwargs["env"]["MYSQL_PWD"], "mock-only")
        self.assertIn("GRANT ALL PRIVILEGES ON `wordpress`.* TO 'wpapp'@'%'", call.kwargs["input"])
        self.assertIn("REQUIRE SSL", call.kwargs["input"])

    def test_reject_invalid_secret(self):
        with self.assertRaises(ValueError):
            bootstrap_database.user_sql("invalid'password")


class Templates(unittest.TestCase):
    cli = "bicep"

    def evaluate(self, overrides=""):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            shutil.copytree(ROOT / "bicep", work / "bicep")
            shutil.copyfile(ROOT / "wordpress-settings.json", work / "wordpress-settings.json")
            sample = work / "bicep/main.bicepparam"
            with sample.open("a", encoding="utf-8") as output:
                output.write("\n" + overrides)
            subprocess.run([self.cli, "snapshot", str(sample), "--mode", "overwrite",
                            "--resource-group", "rg-site", "--location", "eastus",
                            "--subscription-id", "00000000-0000-0000-0000-000000000001"],
                           check=True, env={**os.environ, "MYSQL_ADMIN_PASSWORD": secrets.token_urlsafe(32)})
            result = json.loads(sample.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            self.assertEqual(result["diagnostics"], [])
            return result["predictedResources"]

    def test_private_defaults(self):
        resources = self.evaluate()
        types = {r["type"] for r in resources}
        self.assertNotIn("Microsoft.Cdn/profiles", types)
        self.assertNotIn("Microsoft.Insights/diagnosticSettings", types)
        props = next(r["properties"] for r in resources if r["type"] == "Microsoft.Web/sites")
        self.assertFalse(props["enabled"])
        self.assertFalse(props["siteConfig"]["vnetRouteAllEnabled"])
        self.assertEqual(props["publicNetworkAccess"], "Disabled")
        self.assertTrue(props["httpsOnly"])
        self.assertTrue(props["siteConfig"]["linuxFxVersion"].endswith("wordpress-debian-php:8.4_20261119.5.tuxprod"))
        settings = {s["name"]: s["value"] for s in props["siteConfig"]["appSettings"]}
        self.assertEqual(settings["DATABASE_USERNAME"], "wpapp")
        self.assertEqual(settings["WEBSITES_ENABLE_APP_SERVICE_STORAGE"], "true")
        for key in ("DATABASE_PASSWORD", "WORDPRESS_ADMIN_PASSWORD"):
            self.assertTrue(settings[key].startswith("@Microsoft.KeyVault("))
        grants = [r for r in resources if r["type"] == "Microsoft.Authorization/roleAssignments"]
        self.assertEqual(len(grants), 2)
        self.assertTrue(all("/secrets/wordpress-" in r["id"] for r in grants))
        server = next(r for r in resources if r["type"] == "Microsoft.DBforMySQL/flexibleServers")
        self.assertEqual(server["properties"]["network"]["publicNetworkAccess"], "Disabled")
        self.assertEqual(server["properties"]["highAvailability"]["mode"], "Disabled")
        self.assertEqual(server["properties"]["version"], "8.4")
        self.assertTrue(any(r["type"].endswith("flexibleServers/databases") and r["name"].endswith("/wordpress")
                            for r in resources))
        endpoints = [r for r in resources if r["type"] == "Microsoft.Network/privateEndpoints"]
        self.assertEqual({r["properties"]["privateLinkServiceConnections"][0]["properties"]["groupIds"][0]
                          for r in endpoints}, {"mysqlServer", "sites"})
        self.assertEqual({r["name"] for r in resources if r["type"] == "Microsoft.Network/privateDnsZones"},
                         {"privatelink.mysql.database.azure.com", "privatelink.azurewebsites.net"})

    def test_published_with_standby(self):
        resources = self.evaluate("param logAnalyticsWorkspaceId = '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-logs/providers/Microsoft.OperationalInsights/workspaces/test'\n"
                                  "param routeAllTrafficViaVnet = true\nparam enableFrontDoor = true\nparam enableDatabaseHa = true\n"
                                  "param edgeAdminCidrs = ['192.0.2.12/32']\nparam siteEnabled = true\n"
                                  "param workerCount = 2\nparam backupRetentionDays = 14\n")
        by_type = {r["type"]: r for r in resources}
        setting = by_type["Microsoft.Insights/diagnosticSettings"]["properties"]
        self.assertTrue(setting["workspaceId"].endswith("/workspaces/test"))
        self.assertEqual({log["category"] for log in setting["logs"]}, {"AppServiceHTTPLogs", "AppServiceConsoleLogs"})
        self.assertEqual(by_type["Microsoft.Web/sites"]["tags"]["ManagedBy"], "Bicep")
        self.assertTrue(by_type["Microsoft.Web/sites"]["properties"]["enabled"])
        self.assertTrue(by_type["Microsoft.Web/sites"]["properties"]["siteConfig"]["vnetRouteAllEnabled"])
        self.assertEqual(by_type["Microsoft.Web/serverfarms"]["sku"]["capacity"], 2)
        server = by_type["Microsoft.DBforMySQL/flexibleServers"]["properties"]
        self.assertEqual(server["backup"]["backupRetentionDays"], 14)
        self.assertEqual(server["highAvailability"]["mode"], "SameZone")
        self.assertEqual(by_type["Microsoft.Cdn/profiles"]["sku"]["name"], "Premium_AzureFrontDoor")
        origin = by_type["Microsoft.Cdn/profiles/originGroups/origins"]["properties"]
        self.assertEqual(origin["sharedPrivateLinkResource"]["groupId"], "sites")
        self.assertTrue(origin["enforceCertificateNameCheck"])
        route = by_type["Microsoft.Cdn/profiles/afdEndpoints/routes"]["properties"]
        self.assertEqual(route["forwardingProtocol"], "HttpsOnly")
        self.assertNotIn("cacheConfiguration", route)
        waf = by_type["Microsoft.Network/FrontDoorWebApplicationFirewallPolicies"]
        self.assertEqual(waf["properties"]["policySettings"]["mode"], "Prevention")
        rule = waf["properties"]["customRules"]["rules"][0]["matchConditions"]
        self.assertEqual(rule[0]["matchValue"], ["/wp-admin", "/wp-login.php"])
        self.assertTrue(rule[1]["negateCondition"])
        self.assertEqual(rule[1]["matchValue"], ["192.0.2.12/32"])
        policy = by_type["Microsoft.Cdn/profiles/securityPolicies"]["properties"]["parameters"]
        self.assertEqual(policy["wafPolicy"]["id"], waf["id"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args, extra = parser.parse_known_args()
    Templates.cli = args.bicep
    unittest.main(argv=[__file__, *extra])
