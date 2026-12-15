"""Check the independent SQL license meters and managed instance storage allowance."""

import json
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

import batch
import inventory
import profiles
import sizing


def resource(case, kind):
    folder = case + "/terraform"
    resources, _, _, _ = inventory.extract(case, folder, inventory.parse(folder))
    (item,) = [r for r in resources if r["type"] == "azurerm_mssql_" + kind]
    return item


class SqlPricingTests(unittest.TestCase):
    def test_general_purpose_license_uses_all_provisioned_vcore_hours(self):
        for case, kind, meter, expected in (
            ("disaster-recovery/sql-auto-failover", "database", "Starter_SqlGPLicense", 1460),
            ("database/sql-managed-instance", "managed_instance", "Starter_SqlMIGPLicense", 2920),
        ):
            item = resource(case, kind)
            self.assertEqual(item["region"], "eastus2")
            for count in (1, 3):
                with self.subTest(case=case, count=count):
                    item["count"] = count
                    rows, _ = batch.mapping(item, [item])
                    compute, license_row = rows[:2]
                    if kind == "database":
                        self.assertEqual(rows[2][0], "Starter_SqlGPStorage")
                        self.assertEqual(rows[2][1]["Quantity"], 416 * count / 10)
                    self.assertEqual(
                        license_row[:3], (meter, {"Quantity": expected * count}, "capacity")
                    )
                    self.assertEqual(compute[2], "capacity")
                    for size in sizing.FACTORS:
                        line = dict(
                            ServiceId=meter, Notes="Capacity. SQL license.", **license_row[1]
                        )
                        self.assertEqual(sizing.resized(line, size), line)

    def test_licenses_match_distinct_global_products(self):
        with TemporaryDirectory() as folder:
            profiles.definitions(folder)
            for meter, service, product in (
                (
                    "Starter_SqlGPLicense",
                    "SQL Database",
                    "SQL Database Single/Elastic Pool General Purpose - SQL License",
                ),
                (
                    "Starter_SqlMIGPLicense",
                    "SQL Managed Instance",
                    "SQL Managed Instance General Purpose - SQL License",
                ),
            ):
                definition = json.loads((Path(folder) / (meter + ".json")).read_text())
                self.assertEqual(definition["retailApiServiceNames"], [service])
                (component,) = definition["components"]
                self.assertTrue(component["strictMeterMatch"])
                self.assertEqual(component["pricingRegion"], "Global")
                self.assertEqual(component["exactProductName"], product)
                self.assertEqual(component["exactSkuName"], "vCore")
                self.assertEqual(component["exactMeterName"], "vCore")
                self.assertEqual(component["exactUnitOfMeasure"], "1 Hour")

    def test_storage_allowance_is_applied_to_each_instance_before_combining(self):
        item = resource("database/sql-managed-instance", "managed_instance")
        self.assertEqual(item["attrs"]["storage_size_in_gb"], 32)
        item["count"] = 3
        for size, billable in ((32, 0), (64, 96), (128, 288)):
            item["attrs"]["storage_size_in_gb"] = size
            rows, _ = batch.mapping(item, [item])
            self.assertEqual(rows[0][1]["StorageGBMonths"], billable)
        for size in (None, 0, 16, 33, 96.5, True):
            item["attrs"]["storage_size_in_gb"] = size
            rows, gaps = batch.mapping(item, [item])
            self.assertNotIn("StorageGBMonths", rows[0][1])
            self.assertTrue(any("32 GB increments" in gap for gap in gaps))

    def test_unverified_license_preserves_only_known_database_charges(self):
        item = resource("database/sql-ledger", "database")
        rows, gaps = batch.mapping(item, [item])
        self.assertEqual([row[0] for row in rows], ["DB_SqlDatabase", "Starter_SqlGPStorage"])
        self.assertEqual(rows[1][1]["Quantity"], 41.6)
        self.assertTrue(any("license type is unspecified" in gap for gap in gaps))
        for license_type in ("BasePrice", "unknown"):
            item["attrs"]["license_type"] = license_type
            rows, gaps = batch.mapping(item, [item])
            self.assertFalse(rows)
            self.assertTrue(gaps)

    def test_data_and_log_storage_are_charged_once(self):
        item = resource("database/sql-ledger", "database")
        for size in (1, 32, 32.0, 64, 128):
            item["attrs"]["max_size_gb"] = size
            rows, _ = batch.mapping(item, [item])
            self.assertNotIn("StorageGB", rows[0][1])
            self.assertEqual(rows[1][1]["Quantity"], size * 13 / 10)
        item["attrs"]["zone_redundant"] = True
        rows, _ = batch.mapping(item, [item])
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0][1]["StorageGB"], 166.4)
        self.assertEqual(rows[0][1]["ZoneRedundant"], "Yes")

    def test_unresolved_storage_settings_do_not_trigger_a_default(self):
        item = resource("database/sql-ledger", "database")
        for change in ({"max_size_gb": None}, {"zone_redundant": None}, {"create_mode": "Copy"}):
            changed = dict(item, attrs={**item["attrs"], **change})
            rows, gaps = batch.mapping(changed, [changed])
            self.assertEqual([row[0] for row in rows], ["DB_SqlDatabase"])
            self.assertNotIn("StorageGB", rows[0][1])
            self.assertTrue(any("storage" in gap for gap in gaps))

    def test_explicit_base_price_assumes_eligible_licenses(self):
        item = resource("database/azure-sql-managed-instance-auto", "managed_instance")
        rows, gaps = batch.mapping(item, [item])
        self.assertEqual([row[0] for row in rows], ["DB_SqlManagedInstance"])
        self.assertEqual(rows[0][1]["ComputeVCoreHours"], 2920)
        self.assertEqual(rows[0][1]["StorageGBMonths"], 0)
        self.assertTrue(any("Azure Hybrid Benefit" in gap for gap in gaps))

    def test_unverified_instance_and_pool_do_not_pick_a_license(self):
        item = resource("database/sql-managed-instance", "managed_instance")
        for key, value in (("license_type", None), ("license_type", "unknown"), ("vcores", 1.5)):
            changed = dict(item, attrs={**item["attrs"], key: value})
            rows, gaps = batch.mapping(changed, [changed])
            self.assertFalse(rows)
            self.assertTrue(gaps)
        db = resource("disaster-recovery/sql-auto-failover", "database")
        for pool in (None, "shared"):
            db["attrs"]["elastic_pool_id"] = pool
            rows, gaps = batch.mapping(db, [db])
            self.assertFalse(rows)
            if pool is None:
                self.assertTrue(gaps)

    def test_other_tiers_never_pick_the_general_purpose_license(self):
        item = resource("database/sql-hyperscale", "database")
        rows, _ = batch.mapping(item, [item])
        self.assertEqual(
            [row[0] for row in rows], ["DB_SqlDatabase", "Starter_SqlHyperscaleStorage"]
        )
        self.assertEqual(rows[0][1]["SkuOrTier"], "Hyperscale")
        self.assertEqual(rows[1][1]["Quantity"], 10)
        mi = resource("database/sql-managed-instance", "managed_instance")
        for template, sku in ((item, "BC_Gen5_4"), (mi, "BC_Gen5")):
            template["attrs"]["sku_name"] = sku
            rows, gaps = batch.mapping(template, [template])
            self.assertEqual(len(rows), 1)
            self.assertTrue(any("Business Critical SQL license" in gap for gap in gaps))


if __name__ == "__main__":
    unittest.main()
