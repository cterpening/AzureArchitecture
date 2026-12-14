"""Check ingestion pilot against the saved calculator examples and input constraints."""

import csv
import io
import unittest
from contextlib import redirect_stderr
from decimal import Decimal
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from pilots import ingestion


def group(mb, table="Perf", plan="Analytics", billable="true"):
    return ["2026-11", table, plan, billable, "Mbytes", str(mb)]


class IngestionTests(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.file = Path(folder.name) / "usage.csv"

    def price(self, *rows, prior="0", header=None):
        with self.file.open("w", encoding="utf-8-sig", newline="") as stream:
            writer = csv.writer(stream)
            writer.writerow(ingestion.HEADER if header is None else header)
            writer.writerows(rows)
        return ingestion.estimate(prior, usage=self.file)

    def test_catalog_comparison_and_exact_first_charged_byte(self):
        for mb, expected in [
            ("2500", "0"),
            ("5000", "0"),
            ("5000.000001", "0.00000000276"),
            ("10000", "13.8"),
            ("40000", "96.6"),
            ("100000", "262.2"),
        ]:
            self.assertEqual(self.price(group(mb))["monthlyUSD"], expected)

    def test_shared_allowance_applies_once_after_aggregation(self):
        rows = [group("1200"), group("2100", "Table1"), group("2700", "Table2")]
        result = self.price(*rows, prior="2.5")
        self.assertEqual(result, self.price(*reversed(rows), prior="2.5"))
        self.assertEqual(result["billableGB"], "6")
        self.assertEqual(result["chargeableGB"], "3.5")
        self.assertEqual(result["allowanceUsedGB"], "2.5")
        self.assertEqual(result["monthlyUSD"], "9.66")
        self.assertEqual(self.price(*rows, prior="10")["monthlyUSD"], "16.56")

    def test_report_other_plans_without_pricing_them(self):
        result = self.price(
            group("2500"),
            group("1000", plan="Basic"),
            group("5000", "Table1", "Auxiliary"),
            group("7", "Heartbeat", "", "False"),
        )
        self.assertEqual(result["byTableGB"], {"Perf": "2.5"})
        self.assertEqual(
            result["excludedGB"], {"Basic": "1", "Auxiliary": "5", "nonbillable": "0.007"}
        )
        self.assertEqual(result["monthlyUSD"], "0")

    def test_missing_data_is_not_measured_zero(self):
        for rows in ([], [group("10", plan="Basic")], [group("10", billable="false")]):
            with self.assertRaises(ValueError):
                self.price(*rows)
        self.assertEqual(self.price(group("0"))["monthlyUSD"], "0")

    def test_reject_mixed_months_duplicates_and_malformed_exports(self):
        for i, bad in enumerate(("2026-13", "CustomerName", "Legacy", "1", "GB", "NaN")):
            row = group("2000")
            row[i] = bad
            with self.assertRaises(ValueError):
                self.price(row)
        with self.assertRaises(ValueError):
            self.price(group("1"), group("1", billable="TRUE"))
        with self.assertRaises(ValueError):
            self.price(group("1"), ["2026-12", *group("2", "Table3")[1:]])
        with self.assertRaises(ValueError):
            self.price(group("10"), header=[*ingestion.HEADER, "RawMessage"])
        with self.assertRaises(ValueError):
            self.price([*group("1"), "private"])

    def test_bad_allowance_or_usage_rejected(self):
        for value in ("", "-1", "1e2", "NaN", "inf", "1 GB"):
            with self.assertRaises(ValueError):
                self.price(group("10"), prior=value)
            with self.assertRaises(ValueError):
                self.price(group(value))

    def test_reject_wrong_unit_in_catalog(self):
        changed = ingestion.RATES.read_text(encoding="utf-8").replace("1 GB,", "1 MB,")
        self.file.write_text(changed, encoding="utf-8")
        with patch.object(ingestion, "RATES", self.file), self.assertRaises(ValueError):
            ingestion.estimate("0", demo="normal")

    def test_demos_match_independent_event_count(self):
        for mode, extra in [("normal", 0), ("burst", 1_440_000_000)]:
            gross = Decimal(43_200 * (100_000 + 10_000 + 10_000) + extra) / 1_000_000_000
            for prior in ("0", "3", "5"):
                report = ingestion.estimate(prior, demo=mode)
                billed = gross - 5 + Decimal(prior)
                self.assertEqual(report["mode"], "synthetic-" + mode)
                self.assertEqual(Decimal(report["billableGB"]), gross)
                self.assertEqual(Decimal(report["monthlyUSD"]), billed * Decimal("2.76"))

    def test_cli_masks_unapproved_names(self):
        self.file.write_text(
            ",".join(ingestion.HEADER) + "\n2026-11,CustomerName,Analytics,true,Mbytes,100\n",
            encoding="utf-8",
        )
        args = ["ingestion.py", "--usage", str(self.file), "--prior-gb", "5"]
        errors = io.StringIO()
        with patch("sys.argv", args), redirect_stderr(errors), self.assertRaises(SystemExit):
            ingestion.main()
        self.assertNotIn("CustomerName", errors.getvalue())
