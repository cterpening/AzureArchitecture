"""Validate the gaming database's autoscale floor and its ownership boundaries."""

import unittest
from copy import deepcopy
from decimal import Decimal

import batch
import independent_prices
import inventory
import sizing

CASE = "industry/gaming-backend"
FOLDER = CASE + "/terraform"
ACCOUNT = "azurerm_cosmosdb_account"
DATABASE = "azurerm_cosmosdb_sql_database"
CONTAINER = "azurerm_cosmosdb_sql_container"


def find(rows, kind):
    return next(r for r in rows if r["type"] == kind)


def charges(rows):
    return batch.mapping(find(rows, ACCOUNT), rows)[0]


class CosmosAutoscaleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = inventory.parse(FOLDER)
        cls.rows, *_ = inventory.extract(CASE, FOLDER, cls.docs)

    def test_one_shared_database_with_four_containers(self):
        self.assertEqual(sum(r["type"] == CONTAINER for r in self.rows), 4)
        peak = find(self.rows, DATABASE)["attrs"]["autoscale_settings"][0]["max_throughput"]
        self.assertEqual(peak, 4000)
        ((service, fields, basis, note),) = charges(self.rows)
        self.assertEqual((service, basis), ("Starter_CosmosAutoscale", "capacity"))
        self.assertEqual(fields, {"Quantity": 4380})
        for term in ("400 RU/s", "4,000 RU/s", "1.5", "Hourly peaks", "$350.40"):
            self.assertIn(term, note)
        row = {
            "ServiceId": service,
            "Currency": "USD",
            "Region": "eastus2",
            "Notes": "Capacity. " + note,
            **fields,
        }
        rates = independent_prices.Catalog()
        (meter,) = rates.charges(row)
        self.assertEqual((meter.meter, meter.unit), ("100 RU/s", "1/Hour"))
        self.assertEqual(meter.bands, ((4380, Decimal("0.008")),))
        self.assertEqual(meter.monthly, Decimal("35.04"))
        self.assertEqual(rates.monthly(dict(row, Quantity=43800)), Decimal("350.40"))
        for size in sizing.FACTORS:
            self.assertEqual(sizing.resized(row, size), row)
        for child in self.rows:
            if child["type"] in (DATABASE, CONTAINER):
                self.assertFalse(batch.mapping(child, self.rows)[0])

    def test_unsupported_or_unresolved_inputs_keep_the_review_gap(self):
        for kind, key, value in (
            (ACCOUNT, "kind", "MongoDB"),
            (ACCOUNT, "offer_type", None),
            (ACCOUNT, "location", "eastus"),
            (ACCOUNT, "multiple_write_locations_enabled", True),
            (ACCOUNT, "multiple_write_locations_enabled", None),
            (ACCOUNT, "free_tier_enabled", True),
            (ACCOUNT, "free_tier_enabled", None),
            (ACCOUNT, "capabilities", [{"name": "EnableServerless"}]),
            (ACCOUNT, "geo_location", [{"location": "westus2", "failover_priority": 0}]),
            (ACCOUNT, "geo_location", [{"location": "eastus2", "zone_redundant": True}]),
            (ACCOUNT, "dynamic", [{"geo_location": {"for_each": None}}]),
            (ACCOUNT, "dynamic", [{"geo_location": {"for_each": ["westus2"]}}]),
            (DATABASE, "autoscale_settings", [{"max_throughput": None}]),
            (DATABASE, "autoscale_settings", [{"max_throughput": 8000}]),
            (DATABASE, "autoscale_settings", [{"max_throughput": 4000.0}]),
            (DATABASE, "autoscale_settings", []),
            (DATABASE, "throughput", 400),
            (DATABASE, "provider", "azurerm.other"),
            (CONTAINER, "throughput", None),
            (CONTAINER, "throughput", 400),
            (CONTAINER, "autoscale_settings", [{"max_throughput": 4000}]),
            (CONTAINER, "database_name", "other"),
        ):
            with self.subTest(kind=kind, key=key, value=value):
                rows = deepcopy(self.rows)
                find(rows, kind)["attrs"][key] = value
                self.assertFalse(charges(rows))

    def test_ambiguous_owners_and_unresolved_counts(self):
        for kind in (ACCOUNT, DATABASE, CONTAINER):
            self.assertFalse(charges([*self.rows, find(self.rows, kind)]))
            for field, value in (("count", 2), ("count", True), ("count", None), ("region", None)):
                rows = deepcopy(self.rows)
                find(rows, kind)[field] = value
                self.assertFalse(charges(rows))

    def test_source_references_must_bind_the_generated_names(self):
        for kind, name, field in (
            (DATABASE, "game", "account_name"),
            (CONTAINER, "players", "account_name"),
            (CONTAINER, "players", "database_name"),
        ):
            docs = deepcopy(self.docs)
            for item in docs["cosmos-db.tf"]["resource"]:
                if name in item.get(kind, {}):
                    item[kind][name][field] = "${var.another_owner}"
            changed, *_ = inventory.extract(CASE, FOLDER, docs)
            self.assertFalse(charges(changed))


if __name__ == "__main__":
    unittest.main()
