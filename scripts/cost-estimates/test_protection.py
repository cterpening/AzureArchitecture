"""Check backup sizing bands and per-machine Site Recovery allowances."""

import unittest
from pathlib import Path

import hcl2
from protection import backup, recovery


class ProtectionTests(unittest.TestCase):
    def test_four_existing_multitier_items_have_separate_eligibility_windows(self):
        source = (
            Path(__file__).resolve().parents[2]
            / "devops/site-recovery/terraform/tests/multitier.tftest.hcl"
        )
        fixture = hcl2.loads(source.read_text(encoding="utf-8"))["variables"][0][
            "multitier_recovery"
        ]
        machines = [
            item for key in ("data_items", "business_items", "web_items") for item in fixture[key]
        ]
        self.assertCountEqual(machines, ["database", "api-a", "api-b", "web"])
        for start, expected in (("2026-10-01", "100.00"), ("2026-12-01", "0.00")):
            result = recovery("2026-12", [(start, "2026-12-31") for _ in machines])
            self.assertEqual(result["incrementalMonthlyUSD"], expected)

    def test_vms_are_sized_separately_including_fractional_sizes(self):
        result = backup(["50", "50.01", "500", "500.001", "1200"], "GRS", "125.5")
        self.assertEqual(result["protectedInstanceUnits"], "7.5")
        self.assertEqual(result["protectedVMsUSD"], "75.00")
        self.assertEqual(result["vaultStorageUSD"], "5.62")
        self.assertEqual(result["incrementalMonthlyUSD"], "80.62")
        self.assertEqual(backup(["10", "20"], "LRS", "0")["protectedVMsUSD"], "10.00")

    def test_redundancy_is_explicit_and_storage_billed_once(self):
        for mode, cost in [("LRS", "2.24"), ("ZRS", "2.80"), ("GRS", "4.48"), ("RA-GRS", "5.69")]:
            self.assertEqual(backup(["250", "750"], mode, "100")["vaultStorageUSD"], cost)
        self.assertEqual(backup(["50", "501"], "RA-GRS", "500")["incrementalMonthlyUSD"], "53.45")

    def test_reject_unknown_quantities_and_invalid_units(self):
        for value in ("", "0", "-1", "1e3", "NaN", "Infinity", "250 GB", "1,200"):
            with self.assertRaises(ValueError):
                backup([value], "GRS", "0")
        for args in [([], "GRS", "0"), (["1"], "GeoRedundant", "1"), (["2"], "LRS", "")]:
            with self.assertRaises(ValueError):
                backup(*args)

    def test_day_31_is_free_day_32_is_paid(self):
        for end, charged, fee in [(1, 0, "0.00"), (2, 1, "0.81"), (31, 30, "24.19")]:
            r = recovery("2026-12", [("2026-11-01", f"2026-12-{end:02d}")])
            self.assertEqual(r["freeInstanceDays"], 1)
            self.assertEqual(r["billableInstanceDays"], charged)
            self.assertEqual(r["incrementalMonthlyUSD"], fee)

    def test_grant_per_instance_and_month_clipping(self):
        r = recovery(
            "2026-12",
            [
                ("2026-10-01", "2027-01-09"),
                ("2026-11-15", "2026-12-31"),
                ("2026-12-01", "2026-12-31"),
            ],
        )
        self.assertEqual(r["protectedInstanceDays"], 93)
        self.assertEqual(r["billableInstanceDays"], 47)
        self.assertEqual(r["incrementalMonthlyUSD"], "37.90")
        r = recovery("2024-02", [("2024-01-01", "2024-02-29")])
        self.assertEqual(r["billableInstanceDays"], 29)
        self.assertEqual(r["incrementalMonthlyUSD"], "25.00")

    def test_require_real_dates_and_at_least_one_day_in_month(self):
        for intervals in [
            [],
            [("2026-02-29", "2026-03-01")],
            [("2026-03-01", "2026-03-03")],
            [("2026-02-03", "2026-02-02")],
            [("20260101", "2026-02-28")],
        ]:
            with self.assertRaises(ValueError):
                recovery("2026-02", intervals)
