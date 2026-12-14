"""Offline regression checks for the published deployment coverage and example inputs."""

import csv
import unittest
from decimal import Decimal
from pathlib import Path
from tempfile import TemporaryDirectory

import batch
import inventory
import profiles
import publish


class CostTests(unittest.TestCase):
    def test_locations_and_disabled_instances(self):
        sample = {
            "main.tf": {
                "variable": [
                    {"location": {"default": "East US 2"}},
                    {"enabled": {"default": False}},
                ],
                "resource": [
                    {"azurerm_resource_group": {"main": {"location": "${var.location}"}}},
                    {
                        "azurerm_service_plan": {
                            "main": {
                                "location": "${azurerm_resource_group.main.location}",
                                "sku_name": "B1",
                                "os_type": "Linux",
                            }
                        }
                    },
                    {"azurerm_key_vault": {"off": {"count": "${var.enabled ? 1 : 0}"}}},
                    {"azurerm_public_ip": {"missing": {"count": "${var.unknown}"}}},
                ],
            }
        }
        rs, issues, places, _ = inventory.extract("example", "example", sample)
        self.assertEqual(len(rs), 2)
        self.assertEqual(places, ["eastus2"])
        self.assertEqual(rs[1]["region"], "eastus2")
        self.assertEqual([gap[0] for gap in issues], ["azurerm_public_ip.missing"])

    def test_conditional_and_stamp_counts(self):
        roots, _ = inventory.cases()
        for name in (
            "reliability/deployment-stamps",
            "networking/front-door-waf/regional-private-origins",
        ):
            folder = roots[name]
            rs, _, _, _ = inventory.extract(name, folder, inventory.parse(folder))
            plans = [r for r in rs if r["type"] == "azurerm_service_plan"]
            self.assertEqual(len(plans), 2)
            self.assertEqual(len({r["address"] for r in plans}), 2)
            self.assertTrue(all(r["region"] for r in plans))

    def test_shared_scopes(self):
        def resource(key):
            return {
                "type": "azurerm_" + key,
                "count": 1,
                "attrs": {"sku": "PerGB2018"},
                "region": "eastus2",
                "address": key,
            }

        rs = [
            resource("eventgrid_topic"),
            resource("eventgrid_domain"),
            resource("log_analytics_workspace"),
            resource("log_analytics_workspace"),
        ]
        rs[-1]["address"] = "second"
        charges = [row for r in rs for row in batch.mapping(r, rs)[0]]
        self.assertEqual([row[0] for row in charges], ["IoT_EventGrid", "Mgmt_LogAnalytics"])
        self.assertEqual(charges[0][1]["Operations100K"], 20)
        self.assertEqual(charges[1][1]["IngestedGB"], 10)

    def test_precision(self):
        values = publish.periods(Decimal("105.5975"))
        self.assertEqual([publish.display(x, False) for x in values], ["3.47", "105.60", "1267.17"])
        self.assertEqual(publish.display(None, False), "")

    def test_published_scopes_and_imports(self):
        roots, starters = inventory.cases()
        with (publish.CAT / "cost-estimates.csv").open(encoding="utf-8", newline="") as f:
            rows = list(csv.DictReader(f))
        self.assertCountEqual(roots.keys(), [r["Path"] for r in rows])
        seen = set()
        mapped = {}
        for row in rows:
            case = row["Path"]
            self.assertEqual(row["Kind"] == "Starter", case in starters)
            self.assertTrue((inventory.ROOT / row["Details"]).is_file())
            if row["Status"] == "Blocked":
                self.assertEqual(row["PricedSubtotalMonth"], "")
                self.assertEqual(row["PricedRows"], "0")
                continue
            with (
                (inventory.ROOT / row["Details"])
                .with_name("inventory.csv")
                .open(encoding="utf-8", newline="") as f
            ):
                inputs = list(csv.DictReader(f, strict=True))
            self.assertEqual(len(inputs), int(row["PricedRows"]))
            self.assertTrue(all(r["Currency"] == "USD" for r in inputs))
            if case == batch.PILOT:
                continue
            for item in inputs:
                self.assertNotIn(item["ResourceId"], seen)
                seen.add(item["ResourceId"])
                self.assertTrue(item["ResourceId"].startswith(case + "/"))
            mapped[case] = {"records": [{"data": r} for r in inputs]}
        with TemporaryDirectory() as out:
            registry = profiles.definitions(Path(out) / "defs")
            self.assertEqual(batch.prepare(mapped, Path(out) / "bulk.csv", registry), len(seen))


if __name__ == "__main__":
    unittest.main()
