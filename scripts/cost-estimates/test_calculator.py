"""Replay the charges observed in the public Azure Pricing Calculator offline."""

import unittest
from collections import defaultdict
from decimal import Decimal
from pathlib import Path
from tempfile import TemporaryDirectory

import batch
import calculator_coverage as checks
import publish
import replay
import sizing


class CalculatorTests(unittest.TestCase):
    def test_comparable_charges_from_published_inventories(self):
        samples = checks.read_csv(checks.CHECKS)
        catalog = publish.CAT / "cost-rates.csv"
        date = replay.snapshot_date(catalog)
        job = {}
        for sample in samples:
            case, size = sample["Path"], sample["Size"]
            selected = checks.selected_rows(sample, checks.inventory(case))
            records = []
            for row in selected:
                row["ResourceId"] = size + "/" + row["ResourceId"]
                records.append({"data": row})
            key = checks.resource(selected[0])
            self.assertNotIn(key, job)
            job[key] = {"records": records, "sample": sample}

        with TemporaryDirectory() as temp:
            batch.price(job, temp, catalog, as_of=date)
            publish.check(Path(temp), job, catalog, as_of=date)

        for key, item in job.items():
            with self.subTest(sample=key):
                sample = item["sample"]
                total = sum(r["result"]["totalMonthlyCost"] for r in item["records"])
                self.assertEqual(publish.display(total, False), sample["ComparableUSD"])

    def test_priority_subtotals_from_calculator_without_estimator(self):
        # These charges have cent-exact subtotals. Other cases can require the
        # estimator's unrounded meter amounts, e.g. two Service Bus namespaces.
        samples = checks.read_csv(checks.CHECKS)
        self.assertEqual(len(samples), 82)
        self.assertEqual(len({sample["Path"] for sample in samples}), 47)
        observations = {}
        for sample in samples:
            selected = checks.selected_rows(sample, checks.inventory(sample["Path"]))
            inputs = checks.signature(selected)
            amount = Decimal(sample["ComparableUSD"])
            product = Decimal(sample["CalculatorProductUSD"])
            self.assertTrue(product.is_finite() and amount.is_finite(), sample)
            self.assertGreaterEqual(product, amount, sample)
            self.assertGreaterEqual(amount, 0, sample)
            if product != amount:
                self.assertIn("Excluded", sample["Notes"], sample)
            self.assertEqual(observations.setdefault(inputs, amount), amount, sample)

        priority = {
            "hybrid/azure-vmware-solution",
            "industry/sap-on-azure/oracle-production",
            "networking/ddos-protection",
            "networking/virtual-wan/massive-scale",
            "security/azure-ddos-ip-protection",
        }
        published = {
            row["Path"]: row for row in checks.read_csv(publish.CAT / "cost-scenarios.csv")
        }
        for case in sorted(priority):
            rows = checks.inventory(case)
            for size in sizing.FACTORS:
                with self.subTest(case=case, size=size):
                    resources = defaultdict(list)
                    for row in rows:
                        resources[checks.resource(row)].append(sizing.resized(row, size))
                    total = Decimal(0)
                    for address, group in resources.items():
                        inputs = checks.signature(group)
                        self.assertIn(inputs, observations, address)
                        total += observations[inputs]
                    self.assertEqual(total, Decimal(published[case][f"{size}_Month"]))

    def test_coverage_for_every_published_size(self):
        report = checks.read_csv(checks.REPORT)
        self.assertEqual(report, list(checks.coverage()))
        totals = {
            r["Path"]: int(r["PricedRows"])
            for r in checks.read_csv(publish.CAT / "cost-estimates.csv")
        }
        self.assertCountEqual(
            [(r["Path"], r["Size"]) for r in report],
            [(case, size) for case in totals for size in ("S", "M", "L", "XL")],
        )
        for row in report:
            count = sum(int(row[c]) for c in ("DirectRows", "SameInputsRows", "RetailOnlyRows"))
            self.assertEqual(count, totals[row["Path"]], row)
            self.assertEqual(count == 0, row["MonthlyUSD"] == "", row)
            if row["Size"] == "M" and count:
                self.assertLess(int(row["RetailOnlyRows"]), count, row)

    def test_changed_usage_in_the_free_band_requires_a_new_observation(self):
        sample = next(
            s
            for s in checks.read_csv(checks.CHECKS)
            if s["Service"] == "Mgmt_LogAnalytics" and s["Size"] == "S"
        )
        rows = checks.inventory(sample["Path"])
        for row in rows:
            if row["ServiceId"] == sample["Service"]:
                row["IngestedGB"] = "12"  # 3 GB at S, still free but not the observed 2.5 GB.
        with self.assertRaisesRegex(ValueError, "Recheck calculator inputs"):
            checks.selected_rows(sample, rows)

    def test_matching_keeps_regions_quantities_and_bundles_distinct(self):
        endpoint = {"ServiceId": "Starter_PrivateEndpoint", "Region": "eastus", "Quantity": "730"}
        usage = {
            "ServiceId": "Networking_VirtualNetwork",
            "Region": "eastus",
            "PrivateLinkProcessedIngressGB": "1",
            "PrivateLinkProcessedEgressGB": "1",
        }
        observed = checks.signature([endpoint, usage])
        self.assertEqual(observed, checks.signature([dict(usage, Notes="different"), endpoint]))
        self.assertNotEqual(observed, checks.signature([endpoint]))
        self.assertNotEqual(observed, checks.signature([dict(endpoint, Region="eastus2"), usage]))
        self.assertNotEqual(observed, checks.signature([dict(endpoint, Quantity="731"), usage]))
        peering = {
            "ServiceId": "Networking_VirtualNetwork",
            "Region": "eastus",
            "IngressGB": "1",
            "EgressGB": "1",
        }
        self.assertNotEqual(observed, checks.signature([endpoint, peering]))


if __name__ == "__main__":
    unittest.main()
