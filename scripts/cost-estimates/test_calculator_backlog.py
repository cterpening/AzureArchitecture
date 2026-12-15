"""Reconcile the calculator worklist with all published sizes and inventory rows."""

import csv
import json
import unittest
from collections import Counter, defaultdict
from decimal import Decimal
from unittest.mock import patch

import batch
import calculator_backlog as work
import calculator_coverage as coverage
import sizing


class CalculatorBacklogTests(unittest.TestCase):
    def test_published_worklist_is_current(self):
        # A header-only file is valid once every priced input has a comparison.
        with work.REPORT.open(encoding="utf-8-sig", newline="") as stream:
            reader = csv.DictReader(stream, strict=True)
            self.assertEqual(reader.fieldnames, work.FIELDS)
            self.assertEqual(
                list(reader), work.backlog(), "Run calculator_backlog.py to refresh CSV"
            )

    def test_every_sized_row_accounted_for_once(self):
        expected = {(r["Path"], r["Size"]): r for r in coverage.read_csv(coverage.REPORT)}
        pending = defaultdict(list)
        for case, size, groups in coverage.classified():
            path = case["Path"]
            entry = expected.pop((path, size))
            original = [sizing.resized(row, size) for row in coverage.inventory(path)]
            classified = [row for _, _, rows in groups for row in rows]
            with self.subTest(case=path, size=size):
                self.assertCountEqual(classified, original)
                services = []
                for column, address, rows in groups:
                    if column == "RetailOnly":
                        services.extend(row["ServiceId"] for row in rows)
                        pending[coverage.signature(rows)].append(
                            (path, size, address.removeprefix(path + "/"))
                        )
                self.assertEqual(len(services), int(entry["RetailOnlyRows"]))
                self.assertEqual(" / ".join(sorted(services)), entry["RetailOnlyServices"])
        self.assertFalse(expected)

        for record in work.backlog():
            inputs = json.loads(record["Inputs"])
            # Pop the signature so a second work item for it always fails.
            uses = pending.pop(coverage.signature(inputs))
            paths = {p for p, _, _ in uses}
            self.assertIn((record["Path"], record["Size"], record["Resource"]), uses)
            coverage.selected_rows(record, coverage.inventory(record["Path"]))
            self.assertEqual(record["AffectedPaths"].split(" | "), sorted(paths))
            self.assertEqual(int(record["Deployments"]), len(paths))
            self.assertEqual(int(record["Resources"]), len({(p, a) for p, _, a in uses}))
            sizes = Counter(s for _, s, _ in uses)
            for size in sizing.FACTORS:
                self.assertEqual(int(record[size + "Rows"]), sizes[size] * len(inputs))
            self.assertEqual(int(record["RetailOnlyRows"]), len(uses) * len(inputs))
        self.assertFalse(pending)

    def test_limits_only_annotate_the_exact_pending_configuration(self):
        limit = {
            "ReviewDate": "2026-12-14",
            "Inputs": '[{"Region":"eastus","Quantity":"0.25"}]',
            "CalculatorLimit": "The calculator resets the quantity to 1.",
        }
        rows = [
            {"Inputs": limit["Inputs"], "MonthlyUSD": "0.13"},
            {"Inputs": limit["Inputs"].replace("eastus", "eastus2")},
        ]
        work.apply_limits(rows, [limit])
        self.assertEqual(rows[0]["MonthlyUSD"], "0.13")
        self.assertEqual(rows[0]["LimitReviewed"], limit["ReviewDate"])
        self.assertEqual(rows[0]["CalculatorLimit"], limit["CalculatorLimit"])
        self.assertNotIn("CalculatorLimit", rows[1])
        for invalid in (
            [limit, limit],
            [dict(limit, Inputs=limit["Inputs"].replace("0.25", "1"))],
            [dict(limit, ReviewDate="")],
            [dict(limit, CalculatorLimit=" ")],
        ):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                work.apply_limits(rows, invalid)

    def test_multiple_groups_at_one_address_and_two_region_product(self):
        east = {"Region": "eastus", "ServiceId": "VM", "Quantity": "1"}
        west = dict(east, Region="westus")
        group = ("RetailOnly", "case/host", [west, east])
        other = ("RetailOnly", "case/host", [dict(east, ServiceId="Disk")])
        cases = [
            ({"Path": "case"}, "S", [group, ("Direct", "case/host", [east])]),
            ({"Path": "case"}, "M", [other, group]),
        ]
        with (
            patch.object(coverage, "classified", return_value=cases),
            patch.object(coverage, "read_csv", return_value=[]),
            patch.object(work.prices, "Catalog") as catalog,
        ):
            catalog.return_value.monthly.return_value = Decimal("0.005")
            first, second = work.backlog()
        self.assertEqual(first["Region"], "eastus + westus")
        self.assertEqual(first["Service"], "VM + VM")
        self.assertEqual(first["Size"], "M")
        self.assertEqual(first["RetailOnlyRows"], "4")
        self.assertEqual(first["MonthlyUSD"], "0.01")  # Round after summing the pair.
        self.assertEqual(second["Service"], "Disk")

    def test_different_snapshot_amounts_cannot_share_a_quote(self):
        item = ("RetailOnly", "host", [{"ServiceId": "VM", "Region": "eastus"}])
        cases = [({"Path": p}, "M", [item]) for p in ("ordinary", batch.PILOT)]
        with (
            patch.object(coverage, "classified", return_value=cases),
            patch.object(work.prices, "Catalog") as catalog,
        ):
            catalog.return_value.monthly.side_effect = [Decimal("1.001"), Decimal("1.002")]
            with self.assertRaisesRegex(ValueError, "Conflicting prices"):
                work.backlog()


if __name__ == "__main__":
    unittest.main()
