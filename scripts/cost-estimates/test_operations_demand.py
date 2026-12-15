"""Verify operating quantities and the boundaries of the checked-in configurations."""

import unittest
from collections import defaultdict
from pathlib import Path
from unittest.mock import patch

import hcl2
import operations_demand as demand


class OperationsDemandTests(unittest.TestCase):
    def test_illustrations_and_units_are_separate_from_pricing(self):
        rows = demand.scenarios()
        amounts = defaultdict(list)
        ids = set()
        for row in rows:
            self.assertEqual(
                set(row),
                {
                    "path",
                    "driver",
                    "scenario",
                    "quantity",
                    "unit",
                    "assumptions",
                    "source",
                    "exclusions",
                },
            )
            self.assertTrue(row["source"].startswith(row["path"] + "/terraform/"))
            self.assertTrue((demand.ROOT / row["source"]).is_file())
            self.assertTrue(row["assumptions"] and row["exclusions"])
            ids.add((row["path"], row["driver"], row["scenario"]))
            amounts[row["path"], row["unit"]].append(row["quantity"])
        self.assertEqual(len(ids), len(rows))
        self.assertEqual(
            amounts,
            {
                ("devops/azure-dashboard", "queries/month"): [0, 100],
                ("devops/monitor-workbooks", "queries/month"): [0, 200],
                ("devops/azure-monitor-logs", "GB"): [90, 180],
                ("devops/service-health-alerts", "emails/month"): [1, 4],
                ("devops/chaos-studio", "target-minutes/month"): [0, 60],
                ("devops/image-builder", "VM-minutes"): [30, 90],
                ("devops/image-builder", "regional versions"): [1, 2],
                ("devops/azure-dev-box", "box-hours/month"): [0, 160, 730],
                ("devops/deployment-environments", "group-hours"): [0, 8, 16],
                ("devops/devtest-labs", "VM-hours/month"): [160, 800],
                ("devops/lab-services", "seat-hours"): [10, 50],
                ("disaster-recovery/backup-vault", "GiB"): [0, 30, 300],
            },
        )

    def test_scaffolding_has_no_implicit_pool_environment_or_protected_account(self):
        common = ["resource_group", "log_analytics_workspace", "monitor_diagnostic_setting"]
        for case in (
            "devops/azure-dev-box",
            "devops/deployment-environments",
            "disaster-recovery/backup-vault",
        ):
            workloads = (
                ["data_protection_backup_vault", "data_protection_backup_policy_blob_storage"]
                if case.startswith("disaster-")
                else ["dev_center", "dev_center_project"]
            )
            kinds = []
            for file in (demand.ROOT / case / "terraform").glob("*.tf"):
                doc = hcl2.loads(file.read_text(encoding="utf-8-sig"))
                self.assertFalse(doc.get("module"))
                kinds.extend(k.removeprefix("azurerm_") for r in doc.get("resource", []) for k in r)
            self.assertCountEqual(kinds, [*common, *workloads])
        # The optional workload comes from a separate Bicep example, never from a box quota.
        template = demand.ROOT / "compute/azure-container-instances/bicep/main.bicep"
        text = template.read_text(encoding="utf-8")
        self.assertEqual(text.count("resource "), 1)
        self.assertIn("resource containerGroup 'Microsoft.ContainerInstance/containerGroups@", text)
        self.assertIn("osType: 'Linux'", text)

    def test_monitoring_sources_share_the_enabled_workspace(self):
        variables = hcl2.loads((demand.ROOT / demand.LOGS / "variables.tf").read_text())
        defaults = {k: v["default"] for block in variables["variable"] for k, v in block.items()}
        self.assertIs(defaults["enable_monitoring"], True)
        self.assertEqual(defaults["log_retention_days"], 30)
        workspace = demand._resources(demand.LOGS + "monitoring.tf")["log_analytics_workspace.main"]
        self.assertEqual(workspace["retention_in_days"], 90)
        for item in demand._resources(demand.LOGS + "azure-monitor-logs.tf").values():
            if "solution_name" in item:
                self.assertEqual(item["count"], workspace["count"])
                self.assertEqual(item["count"], "${var.enable_monitoring ? 1 : 0}")

    def test_configuration_changes_require_review(self):
        read = Path.read_text
        for function, original, replacement in [
            (demand._monitoring, "parts = {}", "parts = { new = {} }"),
            (demand._monitoring, "durationMs = 3600000", "durationMs = 7200000"),
            (demand._monitoring, "retention_in_days   = 90", "retention_in_days   = 30"),
            (demand._alerts, '"ActionRequired"', '"Incident"'),
            (demand._experiments, '"delay"', '"continuous"'),
            (demand._experiments, "[local.location]", '[local.location, "eastus"]'),
            (demand._labs, '"UserOwnedLabVmCount"', '"LabVmCount"'),
            (demand._labs, "capacity = 5", "capacity = 8"),
            (demand._versions, '"P30D"', '"P60D"'),
        ]:

            def changed(path, **kwargs):
                return read(path, **kwargs).replace(original, replacement)

            with self.subTest(original=original), patch.object(Path, "read_text", changed):
                with self.assertRaisesRegex(ValueError, "Review demand assumptions"):
                    list(function())
