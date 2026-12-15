"""Check the live worklist and replacement of one limited inventory at a time."""

import csv
import unittest
from decimal import Decimal
from pathlib import Path
from tempfile import TemporaryDirectory

import workload_review as review
from pilots import ingestion


class WorkloadReviewTests(unittest.TestCase):
    def setUp(self):
        self.usage = Path(self.enterContext(TemporaryDirectory())) / "usage.csv"
        self.export("10000")

    def export(self, mb):
        with self.usage.open("w", encoding="utf-8", newline="") as stream:
            writer = csv.writer(stream)
            writer.writerow(ingestion.HEADER)
            writer.writerow(["2026-11", "Perf", "Analytics", "true", "Mbytes", mb])
            writer.writerow(["2026-11", "Table1", "Basic", "true", "Mbytes", "1600"])

    def test_review_contains_only_current_gaps_and_keeps_unknowns_blank(self):
        self.assertEqual(review.REPORT.read_text(encoding="utf-8"), review.render())
        rows = review.index(review.REPORT)
        self.assertEqual(rows.keys(), review.active().keys())
        self.assertNotIn("networking/expressroute-vpn-coexist/private-peering", rows)
        for path, row in rows.items():
            self.assertTrue(all(row[k] for k in ("Evidence", "Measure", "Unit")), path)
            if row["Status"] == "Blocked":
                for key, value in row.items():
                    if "USD" in key:
                        self.assertEqual(value, "", (path, key))
                continue
            # Separate arithmetic check for the four no-allowance scenarios.
            price = Decimal("2.76" if row["Region"] == "eastus2" else "2.30")
            vault = row["Scope"] == "Logs or secrets only"
            for size, gb in zip(("S", "M", "L", "XL"), ("2.5", "10", "40", "100"), strict=True):
                cost = Decimal(gb) * (price + (Decimal("0.003") if vault else 0))
                self.assertEqual(row[f"{size}_NoIngestionAllowanceUSD"], review.money(cost), path)

    def test_replacing_every_limited_case_preserves_its_region_and_other_meters(self):
        regions = set()
        for path, row in review.index(review.REPORT).items():
            if row["Status"] != "Partial":
                continue
            regions.add(row["Region"])
            ops = 10000 if row["Scope"] == "Logs or secrets only" else None
            result = review.measured(path, self.usage, "5", 30, 31, ops)
            self.assertEqual(result["ingestion"]["region"], row["Region"])
            self.assertEqual(result["ingestion"]["excludedGB"], {"Basic": "1.6"})
            self.assertEqual(result["replacementMonthUSD"], row["M_NoIngestionAllowanceUSD"])
            self.assertEqual(
                result["changeFromMUSD"], "13.80" if row["Region"] == "eastus2" else "11.50"
            )
        self.assertEqual(regions, {"eastus", "eastus2", "westus2"})

    def test_retention_precedes_allowance_and_rounding_happens_once(self):
        case = "devops/azure-monitor-logs"
        result = review.measured(case, self.usage, "0", 90, 31)
        self.assertEqual(result["replacementMonthUSD"], "16.13")
        self.assertEqual(result["changeFromMUSD"], "2.33")
        self.assertEqual(
            review.measured(case, self.usage, "0", 90, 90)["replacementMonthUSD"], "13.80"
        )
        self.export("5001")
        # 0.00276 + 5.001 × 12 / 365 × 19 × 0.12 crosses the half-cent threshold.
        self.assertEqual(
            review.measured(case, self.usage, "0", 50, 31)["replacementMonthUSD"], "0.38"
        )
        self.export("0")
        vault = "security/azure-key-vault-advanced"
        self.assertEqual(
            review.measured(vault, self.usage, "0", 30, 31, 0)["replacementMonthUSD"], "0.00"
        )
        self.assertEqual(
            review.measured(vault, self.usage, "0", 30, 31, 2500)["replacementMonthUSD"], "0.01"
        )

    def test_missing_evidence_cannot_be_replaced_with_an_unrelated_charge(self):
        for case, count in (
            ("networking/network-security-module", None),
            ("networking/expressroute-vpn-coexist/private-peering", None),
            ("devops/azure-monitor-logs", 0),
            ("security/key-vault-managed-hsm", None),
            ("security/key-vault-managed-hsm", -1),
        ):
            with self.subTest(case=case), self.assertRaises(ValueError):
                review.measured(case, self.usage, "0", 90, 31, count)
        with self.assertRaises(ValueError):
            ingestion.estimate("0", usage=self.usage, region="unresolved")
