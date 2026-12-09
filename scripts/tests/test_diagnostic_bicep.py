"""Regression checks against compiled ARM for diagnostic settings with service-specific scopes."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import unittest


ROOT = Path(__file__).resolve().parents[2]
BICEP = os.environ.get("BICEP_CLI") or shutil.which("bicep")


@unittest.skipUnless(BICEP, "Set BICEP_CLI to run compiled ARM checks")
class DiagnosticScopeTests(unittest.TestCase):
    def settings(self, starter):
        result = subprocess.run([BICEP, "build", str(ROOT / starter / "bicep/main.bicep"),
                                 "--no-restore", "--stdout"], capture_output=True, check=True)
        template = json.loads(result.stdout)
        resources = template["resources"]
        declarations = resources.values() if isinstance(resources, dict) else resources
        settings = [r for r in declarations if r["type"].lower() == "microsoft.insights/diagnosticsettings"]
        return template["parameters"], settings

    def test_notification_destinations_and_scopes(self):
        params, settings = self.settings("integration/notification-hubs-mobile-push")
        self.assertEqual(params["namespaceLogStorageAccountId"]["defaultValue"], "")
        namespace, = [s for s in settings if "'Microsoft.NotificationHubs/namespaces'" in s["scope"]]
        self.assertEqual(namespace["condition"], "[not(empty(parameters('namespaceLogStorageAccountId')))]")
        self.assertEqual(namespace["properties"], {
            "storageAccountId": "[parameters('namespaceLogStorageAccountId')]",
            "logs": [{"category": "OperationalLogs", "enabled": True}],
        })
        hub, = [s for s in settings if "'Microsoft.NotificationHubs/namespaces/notificationHubs'" in s["scope"]]
        self.assertEqual(hub["properties"]["metrics"], [{"category": "AllMetrics", "enabled": True}])
        self.assertIn("Microsoft.OperationalInsights/workspaces", hub["properties"]["workspaceId"])
        self.assertNotIn("logs", hub["properties"])

    def test_sentinel_health_scope_depends_on_solution(self):
        params, settings = self.settings("security/azure-sentinel")
        setting, = settings
        self.assertTrue(params["enableMonitoring"]["defaultValue"])
        self.assertEqual(setting["condition"], "[parameters('enableMonitoring')]")
        self.assertIn("'Microsoft.SecurityInsights/settings', 'SentinelHealth'", setting["scope"])
        self.assertIn(setting["properties"]["workspaceId"][1:-1], setting["scope"])
        self.assertTrue(any("Microsoft.OperationsManagement/solutions" in dep for dep in setting["dependsOn"]))
        self.assertEqual(setting["properties"]["logs"], [{"categoryGroup": "allLogs", "enabled": True}])
        self.assertNotIn("metrics", setting["properties"])

    def test_cdn_raw_log_and_metrics_at_profile(self):
        _, settings = self.settings("web/static-web-apps-cdn")
        cdn, = [s for s in settings if "'Microsoft.Cdn/profiles'" in s["scope"]]
        self.assertEqual(cdn["properties"]["logs"], [{"category": "AzureCdnAccessLog", "enabled": True}])
        self.assertEqual(cdn["properties"]["metrics"], [{"category": "AllMetrics", "enabled": True}])

    def test_databricks_workspace_audit_only(self):
        _, settings = self.settings("data/databricks-delta-lake")
        db, = [s for s in settings if "'Microsoft.Databricks/workspaces'" in s["scope"]]
        self.assertEqual({log["category"] for log in db["properties"]["logs"] if log["enabled"]},
                         {"dbfs", "clusters", "accounts"})
        self.assertNotIn("metrics", db["properties"])

    def test_fleet_metrics_require_explicit_switch(self):
        params, settings = self.settings("compute/aks-fleet-manager")
        self.assertFalse(params["exportFleetMetrics"]["defaultValue"])
        fleet, = [s for s in settings if "'Microsoft.ContainerService/fleets'" in s["scope"]]
        metrics = fleet["properties"]["metrics"]
        self.assertTrue(metrics.startswith("[if(parameters('exportFleetMetrics'),"))
        self.assertTrue(metrics.endswith(", createArray())]"))
        self.assertIn("'AllMetrics'", metrics)
        self.assertIn({"category": "kube-audit", "enabled": True}, fleet["properties"]["logs"])


if __name__ == "__main__":
    unittest.main()
