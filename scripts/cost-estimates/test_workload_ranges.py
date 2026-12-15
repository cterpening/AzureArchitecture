"""Reconcile the workload comparisons with deployment settings and independent examples."""

import unittest
from collections import Counter
from decimal import Decimal

import hcl2
import inventory
import workload_ranges as ranges
import workload_review


def resources(path, kind):
    folder = path + "/terraform"
    objects = inventory.extract(path, folder, inventory.parse(folder))[0]
    return [r for r in objects if r["type"] == kind]


def attributes(source, block):
    parsed = hcl2.loads((ranges.ROOT / source).read_text(encoding="utf-8-sig"))
    return {name: values for group in parsed[block] for name, values in group.items()}


class WorkloadRangeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = ranges.comparisons()
        cls.cases = workload_review.active()

    def amounts(self, path, driver):
        return {
            r["Scenario"]: r["MonthlyUSD"]
            for r in self.rows
            if r["Path"] == path and r["Driver"] == driver
        }

    def test_reproduce_complete_report(self):
        self.assertEqual(ranges.REPORT.read_text(encoding="utf-8"), ranges.render(self.rows))
        blocked = {p for p, c in self.cases.items() if c["Status"] == "Blocked"}
        self.assertEqual(len(blocked), 22)
        limited = self.cases.keys() - blocked
        self.assertEqual(len(limited), 67)
        logs = [r for r in self.rows if r["Driver"] == "Analytics Logs and any listed vault"]
        self.assertEqual(Counter(r["Path"] for r in logs), dict.fromkeys(limited, 3))
        self.assertTrue(all(r["Treatment"] == "Replacement" for r in logs))
        self.assertEqual(
            {r["Path"] for r in self.rows if r["MonthlyUSD"]} & blocked,
            {
                ranges.AGENT + "agent-pool",
                ranges.AGENT + "stock-requests",
                "compute/aks-baseline/examples/gitops",
                ranges.SENTINEL,
                "storage/netapp-cross-region/enterprise-share",
                "storage/azure-netapp-files/teamcenter/baseline",
            },
        )
        for row in self.rows:
            if row["Treatment"] == "Quantity only":
                self.assertEqual(row["MonthlyUSD"], "")
            else:
                self.assertGreaterEqual(Decimal(row["MonthlyUSD"]), 0)

    def test_bad_rows_fail(self):
        for bad in [
            self.rows + [self.rows[0]],
            [r for r in self.rows if r["Path"] != ranges.SENTINEL],
            [dict(self.rows[0], MonthlyUSD="0.00", Treatment="Quantity only"), *self.rows[1:]],
        ]:
            with self.assertRaises(ValueError):
                ranges.validate(bad, self.cases)
        for invalid in ("-1", "NaN", "Infinity"):
            with self.assertRaises(ValueError):
                ranges.point("p", "d", "s", invalid, "u", "a", "s", "e")

    def test_allowance_vault_and_retention(self):
        key = "Analytics Logs and any listed vault"
        vault = self.amounts("security/key-vault-managed-hsm", key)
        self.assertEqual(
            vault,
            {
                "normal, 0 GB prior": "0.54",
                "burst, 0 GB prior": "4.51",
                "burst, 5 GB prior": "18.31",
            },
        )
        self.assertEqual(
            self.amounts("governance/sovereign-landing-zone", key)["normal, 0 GB prior"], "7.37"
        )
        self.assertEqual(
            self.amounts("integration/azure-logic-apps-consumption", key),
            {
                "normal, 0 GB prior": "0.51",
                "burst, 0 GB prior": "4.48",
                "burst, 5 GB prior": "18.28",
            },
        )

    def test_source_plans_and_workflow(self):
        (account,) = resources("ai-ml/azure-form-recognizer", "azurerm_cognitive_account")
        self.assertEqual(
            (account["region"], account["attrs"]["kind"], account["attrs"]["sku_name"]),
            ("eastus2", "FormRecognizer", "S0"),
        )
        (maps,) = resources("industry/azure-maps", "azurerm_maps_account")
        self.assertEqual((maps["attrs"]["location"], maps["attrs"]["sku_name"]), ("global", "G2"))
        (workflow,) = resources(
            "integration/azure-logic-apps-consumption", "azurerm_logic_app_workflow"
        )
        self.assertEqual(workflow["region"], "eastus2")
        (playbook,) = [
            r
            for r in resources(ranges.SENTINEL, "azapi_resource")
            if r["attrs"]["type"] == "Microsoft.Logic/workflows@2019-05-01"
        ]
        self.assertEqual(playbook["region"], "eastus2")
        self.assertIs(
            attributes(ranges.SENTINEL + "/terraform/main.tf", "variable")["enable_rule"][
                "default"
            ],
            False,
        )

    def test_transaction_bands_and_rounding(self):
        docs = self.amounts("ai-ml/azure-form-recognizer", "Document Intelligence")
        self.assertEqual(docs["read, 1100000 pages"], "1560.00")
        maps = self.amounts("industry/azure-maps", "Route matrices")
        self.assertEqual(maps["50 calls, 0 prior transactions"], "0.00")
        self.assertEqual(maps["50 calls, 1000 prior transactions"], "2.93")
        self.assertEqual(maps["500 calls, 0 prior transactions"], "24.75")
        pilot = self.amounts(ranges.SENTINEL, "Consumption built-in actions")
        self.assertEqual(pilot["1000 cases, 0 prior actions"], "0.00")
        self.assertEqual(pilot["10000 cases, 0 prior actions"], "0.90")
        self.assertEqual(pilot["10000 cases, 4000 prior actions"], "1.00")
        tokens = self.amounts(ranges.AGENT + "agent-pool", "Model tokens")
        self.assertEqual(tokens["outage, 1000 turns, no tokens on failure"], "0.00286")
        self.assertEqual(tokens["ambiguousFallback, 10000 turns, full tokens on failure"], "124.88")

    def test_backup_vault_settings(self):
        for path, mode in ranges.VAULTS.items():
            with self.subTest(path=path):
                (source,) = {
                    r["Source"]
                    for r in self.rows
                    if r["Path"] == path and r["Driver"] == "VM Backup"
                }
                modules = attributes(source, "module")
                vault = modules.get("vault_primary") or modules["vault_main"]
                self.assertEqual(vault["storage_mode_type"], "GeoRedundant")
                self.assertIs(vault["cross_region_restore_enabled"], mode == "RA-GRS")
                self.assertEqual(self.cases[path]["Region"], "eastus2")
                self.assertTrue(resources(path, "azurerm_backup_policy_vm"))
                amounts = self.amounts(path, "VM Backup")
                self.assertEqual(
                    [amounts[f"{size} GB, {mode}"] for size in (50, 51, 500, 501)],
                    ["33.45", "38.45", "38.45", "48.45"]
                    if mode == "RA-GRS"
                    else ["27.40", "32.40", "32.40", "42.40"],
                )

    def test_recovery_allowance_and_route(self):
        for path, primary, secondary in [
            ("devops/site-recovery", "location_primary", "location_secondary"),
            ("disaster-recovery/site-recovery", "location", "dr_location"),
        ]:
            variables = attributes(path + "/terraform/variables.tf", "variable")
            self.assertEqual(
                (variables[primary]["default"], variables[secondary]["default"]),
                ("eastus2", "westus2"),
            )
            self.assertEqual(
                self.amounts(path, "Azure VM replication egress"),
                {"125.5 GB delta": "2.51", "1255 GB delta": "25.10"},
            )
        self.assertFalse(
            self.amounts("disaster-recovery/site-recovery-avs", "Azure VM replication egress")
        )
        self.assertEqual(
            self.amounts("devops/site-recovery", "Site Recovery"),
            {
                "Protected since 2026-12-01": "0.00",
                "Protected since 2026-11-15": "51.61",
                "Protected since 2026-10-01": "100.00",
            },
        )

    def test_messaging_fits_only_and_pool_steps(self):
        service = self.amounts("web/azure-web-pubsub", "Messaging service")
        self.assertEqual(
            service,
            {
                "Free_F1, 20 peak connections": "0.00",
                "Standard_S1, 20 peak connections": "48.30",
                "Standard_S1, 1000 peak connections": "78.30",
            },
        )
        share = self.amounts(
            "storage/netapp-cross-region/enterprise-share", "Replication and extra capacity"
        )
        self.assertEqual(
            [share[f"10minutes, {spare} GiB spare"] for spare in ("100/100", "100/0", "0/0")],
            ["7.77", "309.02", "610.27"],
        )
        self.assertEqual(share["daily, 256/256 GiB spare"], "6.11")
