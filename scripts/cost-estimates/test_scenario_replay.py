"""Replay every published workload size using only its checked-in rates."""

import unittest
from decimal import ROUND_HALF_UP
from decimal import Decimal as D
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import batch
import calculator_coverage
import independent_prices
import inventory
import publish
import replay
import sizing

ROOT = inventory.ROOT
SIZES = ("S", "M", "L", "XL")


def _catalog(filename):
    rows = calculator_coverage.read_csv(ROOT / "catalog" / filename)
    by_path = {r["Path"]: r for r in rows}
    if len(rows) != len(by_path):
        raise ValueError(f"Duplicate deployment in {filename}")
    return by_path


def replay_scenarios():
    """Yield (root, size, checked records), including empty lists for blocked roots."""
    roots, _ = inventory.cases()
    sources = {case: calculator_coverage.inventory(case) for case in roots}

    # Keep the pilot's distinct retail schedule and the four sizes independent.
    # Reprice every row, even when an example shares fixed capacity across sizes.
    pilot = ROOT / batch.PILOT / publish.DETAIL.parent / "retail.csv"
    for catalog in (ROOT / "catalog/cost-rates.csv", pilot):
        instant = replay.snapshot_date(catalog)
        if not instant:
            raise ValueError(f"Missing published snapshot for {catalog}")
        for size in SIZES:
            job = {
                case: {"records": [{"data": sizing.resized(row, size)} for row in rows]}
                for case, rows in sources.items()
                if (case == batch.PILOT) == (catalog == pilot)
            }
            with TemporaryDirectory() as run:
                batch.price(job, run, catalog, as_of=instant)
                publish.check(Path(run), job, catalog, as_of=instant)
            for case, item in job.items():
                yield case, size, item["records"]


def _amounts(case, records):
    # Rebuild the subtotal from its rate bands. The pilot mixes capacity and
    # usage on the SignalR row, so classify each charge separately.
    charges, capacity = [], []
    for record in records:
        for component in record["result"]["components"]:
            cost = sum(
                band["billedQuantity"] * band["unitPrice"] for band in component["rateBands"]
            )
            charges.append(cost)
            fixed = record["data"]["Notes"].startswith("Capacity. ")
            if case == batch.PILOT:
                fixed = component["inputField"] in {"UnitDays", "InstanceCount"}
            if fixed:
                capacity.append(cost)
    return sum(charges) if charges else None, sum(capacity) if capacity else None


def _periods(monthly):
    def display(n):
        precision = D("0.000001") if 0 < n < D("0.005") else D("0.01")
        # Stabilize sub-cent floating-point noise before rounding half-up.
        return format(n.quantize(D("1e-9")).quantize(precision, rounding=ROUND_HALF_UP), "f")

    if monthly is None:
        return {"Day": "", "Month": "", "Year": ""}
    annual = monthly * 12
    return {"Day": display(annual / 365), "Month": display(monthly), "Year": display(annual)}


class ScenarioReplayTests(unittest.TestCase):
    def assert_row_charges(self, record, rates):
        # The serialized quantities and totals can carry floating-point noise.
        tolerance = D("1e-9")
        row = record["data"]
        result = record["result"]
        key = row["ResourceId"]
        expected = sorted(
            (line.region, line.meter, line.unit, line.monthly, line.reported_bands)
            for line in rates.charges(row)
        )
        actual = sorted(
            (
                line["pricingRegion"],
                line["meterName"],
                line["unitOfMeasure"],
                line["monthlyCost"],
                tuple(
                    (band["billedQuantity"], band["unitPrice"])
                    for band in line["rateBands"]
                    if band["billedQuantity"]
                ),
            )
            for line in result["components"]
        )
        self.assertEqual(len(actual), len(expected), key)
        for found, wanted in zip(actual, expected, strict=True):
            self.assertEqual(found[:3], wanted[:3], key)
            meter = key, found[:3]
            self.assertAlmostEqual(found[3], wanted[3], delta=tolerance, msg=meter)
            self.assertEqual(len(found[4]), len(wanted[4]), meter)
            for (qty, price), (units, rate) in zip(found[4], wanted[4], strict=True):
                self.assertEqual(price, rate, meter)
                self.assertAlmostEqual(qty, units, delta=tolerance, msg=meter)
        subtotal = sum(line[3] for line in expected)
        self.assertAlmostEqual(result["totalMonthlyCost"], subtotal, delta=tolerance, msg=key)

    def test_review_amounts_and_open_inputs_match_the_current_catalog(self):
        baseline = _catalog("cost-estimates.csv")
        inputs = _catalog("cost-input-review.csv")
        for case, row in inputs.items():
            item = baseline[case]
            self.assertEqual(row["CurrentScope"], item["Scope"], case)
            self.assertEqual(row["CurrentMonthUSD"], item["PricedSubtotalMonth"], case)
            self.assertEqual(row["Evidence"], item["Details"], case)
            self.assertTrue(row["NextInput"].strip(), case)
            if row["NewCapacityMonthUSD"]:
                self.assertEqual(row["NewCapacityMonthUSD"], item["CapacityMonth"], case)
        for case, item in baseline.items():
            if item["Scope"] in {"No priced rows", "Log ingestion only", "Logs or secrets only"}:
                self.assertIn(case, inputs)

        reviews = calculator_coverage.read_csv(Path(__file__).with_name("scope-checks.csv"))
        self.assertEqual(len(reviews), len({row["Path"] for row in reviews}))
        for row in reviews:
            case = row["Path"]
            self.assertEqual(row["PublishedMUSD"], baseline[case]["PricedSubtotalMonth"], case)
            self.assertEqual(
                row["Decision"] == "Included", row["PreviousMUSD"] != row["PublishedMUSD"], case
            )

    def test_all_published_sizes_and_capacity(self):
        baseline = _catalog("cost-estimates.csv")
        scenarios = _catalog("cost-scenarios.csv")
        rates = {pilot: independent_prices.Catalog(pilot=pilot) for pilot in (False, True)}
        roots, _ = inventory.cases()
        self.assertEqual(roots.keys(), baseline.keys())
        self.assertEqual(roots.keys(), scenarios.keys())
        pending = {(case, size) for case in roots for size in SIZES}
        with patch("httpx.Client.send", side_effect=AssertionError("Expected offline pricing")):
            for case, size, records in replay_scenarios():
                pending.remove((case, size))
                with self.subTest(case=case, size=size):
                    base, scenario = baseline[case], scenarios[case]
                    status = "Partial" if records else "Blocked"
                    self.assertEqual(base["Status"], status)
                    self.assertEqual(scenario["Status"], status)
                    self.assertEqual(int(base["PricedRows"]), len(records))
                    for record in records:
                        self.assert_row_charges(record, rates[case == batch.PILOT])
                    amount, capacity = _amounts(case, records)
                    for period, expected in _periods(amount).items():
                        self.assertEqual(scenario[f"{size}_{period}"], expected, period)
                        if size == "M":
                            self.assertEqual(base["PricedSubtotal" + period], expected, period)
                    if size == "M":
                        for period, expected in _periods(capacity).items():
                            self.assertEqual(base["Capacity" + period], expected, period)
        self.assertFalse(pending)


if __name__ == "__main__":
    unittest.main()
