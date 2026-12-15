"""Verify the configured storage independently of the Flexible Server compute unit."""

import unittest
from copy import deepcopy
from decimal import Decimal
from functools import cache

import batch
import independent_prices
import inventory
import sizing

MYSQL = ("web/moodle-netapp-files", "web/wordpress-aks", "web/wordpress-app-service")
PG_HA = "database/cache-aside-redis-postgresql"
PG_SINGLE = "database/azure-postgresql-geo-redundant"


@cache
def _parsed_server(case):
    folder = case + "/terraform"
    rows, *_ = inventory.extract(case, folder, inventory.parse(folder))
    (resource,) = [
        r
        for r in rows
        if r["type"] in ("azurerm_mysql_flexible_server", "azurerm_postgresql_flexible_server")
    ]
    return resource


def server(case):
    return deepcopy(_parsed_server(case))


class FlexibleStorageTests(unittest.TestCase):
    def test_provisioned_gib_and_storage_rates_for_every_reviewed_general_purpose_server(self):
        catalog = independent_prices.Catalog()
        cases = [
            *((p, "eastus", "MysqlDds4", "MysqlStorage", 32) for p in MYSQL),
            (PG_HA, "eastus2", "PostgresD2ds5", "PostgresStorage", 64),
            (PG_SINGLE, "eastus2", "PgDsv3", "PostgresStorage", 32),
        ]
        for case, region, cpu, disk, gib in cases:
            with self.subTest(case=case):
                r = server(case)
                self.assertEqual((r["region"], r["count"]), (region, 1))
                for count in (1, 2):
                    r["count"] = count
                    (compute, storage), _ = batch.mapping(r, [r])
                    self.assertEqual(
                        compute[:3], ("Starter_" + cpu, {"Quantity": count * 1460}, "capacity")
                    )
                    self.assertEqual(
                        storage[:3], ("Starter_" + disk, {"Quantity": count * gib}, "capacity")
                    )
                    row = {
                        "ServiceId": storage[0],
                        "Region": region,
                        "Currency": "USD",
                        "Notes": "Capacity. " + storage[3],
                        **storage[1],
                    }
                    for size in sizing.FACTORS:
                        charge = catalog.monthly(sizing.resized(row, size))
                        self.assertEqual(charge, Decimal("0.115") * count * gib)

    def test_unresolved_or_alternate_storage_does_not_select_the_default_meter(self):
        for case, key, value in (
            (MYSQL[0], "storage", None),
            (MYSQL[0], "storage", [{"size_gb": None}]),
            (MYSQL[0], "storage", [{"size_gb": 32, "storage_type": "PremiumV2_LRS"}]),
            (MYSQL[1], "high_availability", [{"mode": "ZoneRedundant"}]),
            (PG_SINGLE, "storage_mb", None),
            (PG_SINGLE, "storage_mb", 32),
            (PG_HA, "storage_tier", "P10"),
            (PG_HA, "create_mode", "Replica"),
        ):
            with self.subTest(case=case, key=key):
                r = server(case)
                if key == "high_availability":
                    r["attrs"].pop("dynamic")
                r["attrs"][key] = value
                rows, gaps = batch.mapping(r, [r])
                self.assertEqual(len(rows), 1)
                self.assertIn("storage", " ".join(gaps))
        for case in (
            MYSQL[0],
            PG_HA,
            "database/mysql-flexible-ha",
            "database/mysql-flexible-server",
        ):
            with self.subTest(case=case):
                r = server(case)
                if case in (MYSQL[0], PG_HA):
                    r["region"] = "westus2"
                rows, _ = batch.mapping(r, [r])
                self.assertEqual(len(rows), 1)
                self.assertNotIn("StorageGBMonths", rows[0][1])

    def test_postgres_standby_changes_disk_and_compute_together(self):
        for enabled, copies in (([1], 2), ([], 1), (None, 0)):
            with self.subTest(enabled=enabled):
                r = server(PG_HA)
                r["attrs"]["dynamic"][0]["high_availability"]["for_each"] = enabled
                rows, _ = batch.mapping(r, [r])
                self.assertEqual(
                    [row[1]["Quantity"] for row in rows],
                    [730 * copies, 32 * copies] if copies else [],
                )

    def test_burstable_postgres_keeps_one_storage_component(self):
        r = server("database/postgresql-flexible-server")
        (row,), _ = batch.mapping(r, [r])
        self.assertEqual(row[0], "DB_PostgreSQL")
        self.assertEqual(row[1]["StorageGBMonths"], 32)
