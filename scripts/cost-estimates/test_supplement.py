"""Synthetic fixtures for the offline supplemental charge review."""

import csv
import io
import json
import sys
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import supplement

CASE = "sample/app"
BLOCKED = "sample/empty"
WHEN = "2026-12-13"
PLAN = CASE + "/azurerm_service_plan.main#1"
SHORT = "azurerm_signalr_service.main"


def write_csv(path, lines, headers=None):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=headers or list(lines[0]))
        writer.writeheader()
        writer.writerows(lines)
    return path


def charge(**changes):
    draft = dict(
        Case=CASE,
        ChargeId="sample",
        Action="Add",
        ResourceId="vendor.support",
        Unit="contract",
        Quantity="1",
        UnitPrice="3",
        Period="Month",
        Currency="USD",
        ValidFrom=WHEN,
        ValidThrough=WHEN,
        Source="private-test-reference",
    )
    return {**draft, **changes}


def result(resource, label, cost):
    return dict(
        resourceId=resource,
        serviceId="Fixture",
        scenarioName=label,
        currency="USD",
        region="eastus2",
        status="priced",
        warnings=[],
        errors=[],
        unmatchedMeterCount=0,
        totalMonthlyCost=cost,
        components=[
            dict(matched=True, monthlyCost=cost, rateBands=[dict(billedQuantity=1, unitPrice=cost)])
        ],
    )


class OverlayTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)
        root = self.folder / "repo"
        self.enterContext(patch.object(supplement, "ROOT", root))
        write_csv(
            root / "catalog/cost-estimates.csv",
            [
                dict(
                    Path=CASE,
                    Status="Partial",
                    Scope="Capacity + examples",
                    Currency="USD",
                    Snapshot=WHEN,
                    PricedRows=2,
                    PricedSubtotalMonth="4.00",
                ),
                dict(
                    Path=BLOCKED,
                    Status="Blocked",
                    Scope="No priced rows",
                    Currency="USD",
                    Snapshot=WHEN,
                    PricedRows=0,
                    PricedSubtotalMonth="",
                ),
            ],
        )
        self.lines = [result(PLAN, CASE, 1.234), result(SHORT, "Pilot label", 2.77)]
        write_csv(
            root / CASE / "examples/cost-estimate/inventory.csv",
            [
                dict(
                    ResourceId=r["resourceId"],
                    ScenarioName=r["scenarioName"],
                    ServiceId="Fixture",
                    Currency="USD",
                    Region="eastus2",
                )
                for r in self.lines
            ],
        )
        self.rows = self.folder / "rows.json"
        self.charges = self.folder / "charges.csv"
        self.save_rows()

    def save_rows(self):
        self.rows.write_text(json.dumps(dict(schemaVersion=1, rows=self.lines)), encoding="utf-8")

    def run_review(self, *charges):
        write_csv(self.charges, charges, supplement.FIELDS)
        return supplement.review(CASE, self.charges, WHEN, self.rows)

    def test_header_matches_template(self):
        template = Path(__file__).with_name("supplemental-template.csv")
        with template.open(encoding="utf-8-sig", newline="") as stream:
            self.assertEqual(list(csv.reader(stream)), [supplement.FIELDS])

    def test_documented_hypothetical_overlay(self):
        guide = Path(__file__).with_name("SUPPLEMENTAL.md").read_text(encoding="utf-8")
        sample = guide.split("```csv\n")[1].split("```")[0]
        self.charges.write_text(
            sample.replace("networking/network-security-module", BLOCKED), encoding="utf-8"
        )
        review = supplement.review(BLOCKED, self.charges, WHEN)
        self.assertEqual(review["knownSubtotalUSD"]["month"], "9.30")
        self.assertEqual(review["knownSubtotalUSD"]["year"], "111.60")
        self.assertIsNone(review["baseUSD"])

    def test_periods_and_rounding(self):
        for period, annual in (
            ("Hour", "8760.00"),
            ("Day", "365.00"),
            ("Month", "12.00"),
            ("Year", "1.00"),
        ):
            with self.subTest(period=period):
                r = self.run_review(charge(Period=period, Quantity="2", UnitPrice="0.50"))
                self.assertEqual(r["knownChargesUSD"]["year"], annual)
        # Both input terms look smaller at cent precision. Preserve the original annual basis.
        r = self.run_review(charge(UnitPrice="0.004"))
        self.assertEqual(r["knownSubtotalUSD"], {"day": "0.13", "month": "4.01", "year": "48.10"})
        self.assertFalse(r["complete"])

    def test_replace_whole_row_and_add(self):
        r = self.run_review(
            charge(Action="Replace", ResourceId=SHORT, UnitPrice="2.75"),
            charge(ChargeId="extra", UnitPrice="1"),
        )
        self.assertEqual(r["knownSubtotalUSD"]["month"], "4.98")
        self.assertEqual(r["changes"][0]["removedBaseMonth"], "2.77")
        self.assertEqual(r["retainedBaseUSD"]["year"], "14.81")
        self.assertNotIn("private-test-reference", json.dumps(r))

    def test_missing_replacement_removes_old_charge_and_preserves_original(self):
        r = self.run_review(charge(Action="Replace", ResourceId=PLAN, UnitPrice=""))
        self.assertEqual(r["baseUSD"]["month"], "4.00")
        self.assertEqual(r["knownSubtotalUSD"]["month"], "2.77")
        self.assertEqual(r["changes"][0]["missing"], ["UnitPrice"])
        self.assertIsNone(r["knownChargesUSD"])
        self.assertEqual(r["missingCharges"], 1)

    def test_zero_and_missing_for_blocked_cases(self):
        for quantity, rate, expected in (
            ("0", "3", "0.00"),
            ("1", "0", "0.00"),
            ("1", "3", "3.00"),
            ("", "3", None),
            ("0", "", None),
        ):
            with self.subTest(quantity=quantity, rate=rate):
                write_csv(self.charges, [charge(Case=BLOCKED, Quantity=quantity, UnitPrice=rate)])
                r = supplement.review(BLOCKED, self.charges, WHEN)
                self.assertIsNone(r["baseUSD"])
                self.assertEqual(r["baseStatus"], "Blocked")
                self.assertEqual((r["knownSubtotalUSD"] or {}).get("month"), expected)
        write_csv(self.charges, [charge(Case=BLOCKED, Action="Replace")])
        with self.assertRaises(ValueError):
            supplement.review(BLOCKED, self.charges, WHEN)

    def test_invalid_charges(self):
        for changes in (
            {"Quantity": "-1"},
            {"Quantity": "NaN"},
            {"UnitPrice": "inf"},
            {"UnitPrice": "$10"},
            {"Quantity": "1e3"},
            {"Case": "other"},
            {"Period": "Annual"},
            {"Unit": ""},
            {"Source": "  "},
            {"ValidFrom": "2026-12-14"},
            {"ValidThrough": "2026-12-12"},
            {"ValidThrough": "2027-02-29"},
            {"Currency": "CAD"},
            {"Action": "Remove"},
            {"ResourceId": PLAN},
            {"ResourceId": "AZURERM_SERVICE_PLAN.MAIN"},
            {"ResourceId": SHORT},
            {"Action": "Replace"},
            {"ResourceId": ""},
            {"ChargeId": ""},
        ):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                self.run_review(charge(**changes))

    def test_duplicate_and_empty_files(self):
        for second in (charge(ChargeId="b"), charge(ResourceId="other", ChargeId="SAMPLE")):
            with self.assertRaises(ValueError):
                self.run_review(charge(), second)
        with self.assertRaises(ValueError):
            self.run_review(
                charge(Action="Replace", ResourceId=PLAN),
                charge(ChargeId="b", Action="Replace", ResourceId=PLAN),
            )
        with self.assertRaises(ValueError):
            self.run_review()
        for text in ("Case,Case\nexample,example", ",".join(supplement.FIELDS) + "\nshort"):
            self.charges.write_text(text, encoding="utf-8")
            with self.assertRaises(ValueError):
                supplement.review(CASE, self.charges, WHEN, self.rows)

    def test_replay_identity_and_reconciliation(self):
        for changes in (
            {"currency": "CAD"},
            {"resourceId": SHORT},
            {"resourceId": "other"},
            {"status": "incomplete"},
            {"region": "westus"},
            {"warnings": ["ambiguous"]},
            {"components": []},
            {"totalMonthlyCost": 1.233},
            {"serviceId": "wrong"},
            {"scenarioName": "other"},
        ):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                self.lines[0] = {**result(PLAN, CASE, 1.234), **changes}
                self.save_rows()
                self.run_review(charge())
        self.lines.pop(0)
        self.save_rows()
        with self.assertRaises(ValueError):
            self.run_review(charge())

    def test_alternate_prices_need_explicit_date(self):
        self.lines[0] = result(PLAN, CASE, 7)
        self.save_rows()
        with self.assertRaises(ValueError):
            self.run_review(charge())
        r = supplement.review(CASE, self.charges, WHEN, self.rows, "2026-12-12")
        self.assertTrue(r["alternateReplay"])
        self.assertEqual(r["baseUSD"]["month"], "9.77")
        with self.assertRaises(ValueError):
            supplement.review(CASE, self.charges, WHEN, self.rows, "2026-12-14")

    def test_cli_does_not_publish_or_overwrite(self):
        write_csv(self.charges, [charge()])
        result_path = self.folder / "review.json"
        args = [
            "supplement.py",
            CASE,
            str(self.charges),
            "--rows",
            str(self.rows),
            "--as-of",
            WHEN,
            "--output",
            str(result_path),
        ]
        log = io.StringIO()
        with patch.object(sys, "argv", args), redirect_stdout(log), redirect_stderr(log):
            supplement.main()
            self.assertEqual(
                json.loads(result_path.read_text())["knownSubtotalUSD"]["month"], "7.00"
            )
            with self.assertRaises(SystemExit):
                supplement.main()
            args[-1] = str(supplement.ROOT / "private.json")
            with self.assertRaises(SystemExit):
                supplement.main()
            self.assertFalse((supplement.ROOT / "private.json").exists())
        self.assertNotIn("private-test-reference", log.getvalue())


if __name__ == "__main__":
    unittest.main()
