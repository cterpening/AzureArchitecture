"""Offline checks for optional monthly usage. No Azure access is required."""

import csv
import io
import json
import sys
import unittest
from contextlib import redirect_stderr, redirect_stdout
from decimal import Decimal
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import usage_meters as usage


def amount(model, *entries):
    report = usage.estimate(model, entries)
    return Decimal(report["incrementalMonthlyUSD"])


class UsageMeterTests(unittest.TestCase):
    def test_logic_grant_and_independent_meters(self):
        self.assertEqual(amount("logic", ("actions", "4000", "0")), 0)
        self.assertEqual(amount("logic", ("actions", "1", "4000")), Decimal("0.000025"))
        self.assertEqual(
            amount(
                "logic",
                ("actions", "6000", "2000"),
                ("standard", "800", "0"),
                ("retention", "1.5", "0"),
            ),
            Decimal("0.38"),
        )
        self.assertEqual(amount("logic", ("enterprise", "1", "0")), Decimal("0.001"))

    def test_document_read_tier_is_at_one_million_pages(self):
        self.assertEqual(amount("documents", ("read", "1000000", "0")), 1500)
        self.assertEqual(amount("documents", ("read", "1", "1000000")), Decimal("0.0006"))
        self.assertEqual(
            amount("documents", ("read", "3000", "999000"), ("prebuilt", "200", "0")),
            Decimal("4.70"),
        )
        self.assertEqual(
            amount(
                "documents",
                ("custom", "1000", "0"),
                ("classify", "1000", "0"),
                ("query-fields", "1000", "0"),
                ("addons", "1000", "0"),
            ),
            49,
        )

    def test_maps_by_transaction_and_meter(self):
        for name in ("base-tiles", "traffic-tiles", "geolocation", "timezone", "search"):
            self.assertEqual(amount("maps", (name, "5000", "0")), 0)
            self.assertEqual(amount("maps", (name, "1", "5000")), Decimal("0.0045"))
        for name in ("imagery-tiles", "weather-tiles", "static", "traffic", "weather", "routing"):
            self.assertEqual(amount("maps", (name, "1000", "0")), 0)
            self.assertEqual(amount("maps", (name, "1", "1000")), Decimal("0.0045"))
        self.assertEqual(
            amount("maps", ("search", "2000", "4000"), ("routing", "1130", "0")),
            Decimal("5.085"),
        )

    def test_allocation_is_additive_across_workloads(self):
        for model, name, split, extra in (
            ("logic", "actions", 2051, 2000),
            ("documents", "read", 999999, 3),
            ("maps", "routing", 900, 500),
        ):
            self.assertEqual(
                amount(model, (name, str(split + extra), "0")),
                amount(model, (name, str(split), "0"))
                + amount(model, (name, str(extra), str(split))),
            )

    def test_unknown_duplicate_negative_and_out_of_scope_inputs(self):
        for entries in (
            [],
            [("actions", "1000", "0")],
            [("search", "1", "0"), ("search", "2", "0")],
            [("search", "", "0")],
            [("search", "0", "")],
            [("search", "-1", "0")],
            [("search", "1", "-5")],
            [("search", "1.5", "1")],
            [("search", "1e3", "0")],
            [("search", "NaN", "0")],
            [("search", "1", "499999")],
        ):
            with self.subTest(entries=entries), self.assertRaises(ValueError):
                usage.estimate("maps", entries)

    def test_broken_schedule_fails_closed(self):
        with usage.RATES.open(encoding="utf-8-sig", newline="") as stream:
            rows = list(csv.DictReader(stream))
        selected = [row for row in rows if row["Input"] == "actions"]
        with TemporaryDirectory() as folder:
            rates = Path(folder) / "rates.csv"
            for items in (
                selected[:1],
                [*selected, selected[-1]],
                [selected[0], {**selected[1], "armRegionName": "eastus"}],
                [selected[0], {**selected[1], "unitOfMeasure": "1K"}],
                [selected[0], {**selected[1], "effectiveEndDate": "2026-11-30T00:00:00Z"}],
                [selected[0], {**selected[1], "meterId": "different-meter"}],
            ):
                with rates.open("w", encoding="utf-8", newline="") as stream:
                    writer = csv.DictWriter(stream, fieldnames=rows[0].keys())
                    writer.writeheader()
                    writer.writerows(items)
                with patch.object(usage, "RATES", rates), self.assertRaises(ValueError):
                    amount("logic", ("actions", "10000", "0"))

    def test_cli_lists_only_entered_charges(self):
        args = ["usage_meters.py", "logic", "--usage", "actions", "4001", "0"]
        stream = io.StringIO()
        with patch.object(sys, "argv", args), redirect_stdout(stream):
            usage.main()
        result = json.loads(stream.getvalue())
        self.assertEqual(set(result["meters"]), {"actions"})
        entry = result["meters"]["actions"]
        self.assertEqual(entry["meterId"], "155afecf-5804-4ca4-ae3d-2cff595ab8d4")
        self.assertEqual([Decimal(band["quantity"]) for band in entry["bands"]], [4000, 1])
        self.assertEqual(Decimal(result["incrementalMonthlyUSD"]), Decimal("0.000025"))
        with patch.object(sys, "argv", args[:-1]), redirect_stderr(io.StringIO()):
            with self.assertRaises(SystemExit) as error:
                usage.main()
            self.assertEqual(error.exception.code, 2)
