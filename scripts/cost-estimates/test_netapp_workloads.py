"""Tie the enterprise share and Teamcenter alternatives to their checked-in inputs."""

import unittest
from decimal import Decimal
from unittest.mock import patch

import hcl2
import inventory
import netapp_workloads as models
import platform_services

SHARE = "storage/netapp-cross-region/enterprise-share"
TEAM = "storage/azure-netapp-files/teamcenter/baseline"


class NetAppWorkloadTests(unittest.TestCase):
    def test_share_sites_quota_and_replication_direction(self):
        folder = SHARE + "/terraform"
        data = inventory.parse(folder)
        rows, gaps, regions, used = inventory.extract(SHARE, folder, data)
        self.assertEqual((gaps, regions, used), ([], ["eastus", "westus2"], ["sites"]))
        volumes = {r["address"]: r["attrs"] for r in rows}
        self.assertEqual(
            set(volumes), {"azurerm_netapp_volume.primary", "azurerm_netapp_volume.secondary"}
        )
        self.assertEqual([r["count"] for r in rows], [1, 1])
        sources = {
            name: attrs
            for block in data["main.tf"]["resource"]
            for name, attrs in block.get("azurerm_netapp_volume", {}).items()
        }
        for name, region in (("primary", "eastus"), ("secondary", "westus2")):
            self.assertEqual(sources[name]["storage_quota_in_gb"], "${var.quota_gib}")
            attrs = volumes["azurerm_netapp_volume." + name]
            self.assertEqual((attrs["location"], attrs["service_level"]), (region, "Premium"))
            self.assertEqual((attrs["protocols"], attrs["storage_quota_in_gb"]), (["CIFS"], 100))
        self.assertNotIn("data_protection_replication", volumes["azurerm_netapp_volume.primary"])
        (link,) = sources["secondary"]["data_protection_replication"]
        self.assertEqual(link["replication_frequency"], "${var.replication_schedule}")
        self.assertEqual(link["remote_volume_resource_id"], "${azurerm_netapp_volume.primary.id}")
        (target,) = volumes["azurerm_netapp_volume.secondary"]["data_protection_replication"]
        self.assertEqual(
            (
                target["endpoint_type"],
                target["remote_volume_location"],
                target["replication_frequency"],
            ),
            ("dst", "eastus", "10minutes"),
        )
        fixture = inventory.ROOT / folder / "tests/replication.tftest.hcl"
        runs = hcl2.loads(fixture.read_text(encoding="utf-8"))["run"]
        (daily,) = next(
            r["daily_large_quota"]["variables"] for r in runs if "daily_large_quota" in r
        )
        self.assertEqual(daily, {"quota_gib": 256, "replication_schedule": "daily"})
        self.assertEqual(models.QUOTAS, {"10minutes": 100, "hourly": 100, "daily": 256})

    def test_teamcenter_has_three_streams_in_one_existing_workspace(self):
        docs = inventory.parse(TEAM)
        rows, gaps, regions, used = inventory.extract(TEAM, TEAM, docs)
        self.assertEqual(
            (gaps, regions, used), ([], ["eastus2"], ["tests/tiers.tftest.hcl#location"])
        )
        settings = [r for r in rows if r["type"] == "azurerm_monitor_diagnostic_setting"]
        self.assertCountEqual(
            [r["address"] for r in settings],
            [
                f'azurerm_monitor_diagnostic_setting.nsg["{k}"]'
                for k in ("web", "enterprise", "database")
            ],
        )
        self.assertFalse(
            any(
                r["type"] == "azurerm_log_analytics_workspace" or "netapp" in r["type"]
                for r in rows
            )
        )
        (nsg,) = [
            r["azurerm_monitor_diagnostic_setting"]["nsg"]
            for r in docs["main.tf"]["resource"]
            if "azurerm_monitor_diagnostic_setting" in r
        ]
        self.assertEqual(nsg["enabled_log"], [{"category_group": "allLogs"}])
        self.assertEqual(
            nsg["target_resource_id"], "${azurerm_network_security_group.tier[each.key].id}"
        )
        self.assertEqual(nsg["log_analytics_workspace_id"], "${var.log_analytics_workspace_id}")

    def test_one_transfer_and_no_rebilling_of_shared_capacity(self):
        for schedule, transfer in (("10minutes", "7.77"), ("hourly", "6.66"), ("daily", "6.105")):
            quota = models.QUOTAS[schedule]
            for primary, secondary, sites in (
                (quota, quota, 0),
                (quota - 1, quota, 1),
                (quota, 0, 1),
                (0, 0, 2),
            ):
                with self.subTest(schedule=schedule, primary=primary, secondary=secondary):
                    result = models.share_example(schedule, primary, secondary)
                    self.assertEqual(result["basis"], "illustrative")
                    self.assertEqual(result["transfer"]["totalQuantity"], "55.5")
                    self.assertNotEqual(result["transfer"]["meterId"], result["routeMeterId"])
                    self.assertEqual(
                        result["pools"]["eastus"]["addedGiB"], 1024 * (primary < quota)
                    )
                    self.assertEqual(
                        result["pools"]["westus2"]["addedGiB"], 1024 * (secondary < quota)
                    )
                    growth = Decimal("301.25056") * sites
                    self.assertEqual(Decimal(result["poolExpansionUSD"]), growth)
                    self.assertEqual(Decimal(result["monthlyUSD"]), growth + Decimal(transfer))

    def test_cumulative_changes_can_exceed_quota_and_hours_do_not_scale_gib(self):
        result = models.share("hourly", 100, 100, 100, 0, 360, 0, basis="measured")
        self.assertEqual(Decimal(result["monthlyUSD"]), Decimal("43.2"))
        with (
            patch.object(models, "_rate", return_value={"unitPrice": Decimal("0.11")}),
            self.assertRaisesRegex(ValueError, "route"),
        ):
            models.share_example("hourly", 100, 100)

    def test_three_nsg_logs_share_one_billing_account_allowance(self):
        workspace = {
            "type": "azurerm_log_analytics_workspace",
            "region": "eastus2",
            "attrs": {"sku": "PerGB2018"},
        }
        ((_, fields, _, _),), _ = platform_services.monitoring(workspace, [workspace])
        self.assertEqual(fields["IngestedGB"], 10)
        for size, gb, full, exhausted in (
            ("S", "2.5", "0", "6.90"),
            ("M", "10", "13.80", "27.60"),
            ("L", "40", "96.60", "110.40"),
            ("XL", "100", "262.20", "276.00"),
        ):
            for prior, usd in ((0, full), (5, exhausted)):
                result = models.teamcenter_example(size, prior)
                self.assertEqual((result["billableGB"], result["region"]), (gb, "eastus2"))
                self.assertEqual(Decimal(result["monthlyUSD"]), Decimal(usd))
        measured = models.teamcenter("westus2", "5.5", 2, basis="measured")
        self.assertEqual(Decimal(measured["monthlyUSD"]), Decimal("5.75"))

    def test_incomplete_or_incompatible_inputs_stay_unpriced(self):
        for values in (
            ("weekly", 100, 0, 0),
            ("daily", 125, 0, 0),
            ("hourly", 100, -1, 1),
            ("hourly", 100, True, 0),
            ("daily", 100, 0, None),
        ):
            with self.subTest(values=values), self.assertRaises(ValueError):
                models.share(*values, 0, 0, 0, basis="measured")
        for region, gross, prior in (("westus", 10, 0), ("eastus", None, 0), ("eastus", 10, -1)):
            with self.assertRaises(ValueError):
                models.teamcenter(region, gross, prior, basis="measured")
