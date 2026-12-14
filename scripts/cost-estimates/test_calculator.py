"""Replay the charges observed in the public Azure Pricing Calculator offline."""

import csv
import unittest
from decimal import Decimal
from pathlib import Path
from tempfile import TemporaryDirectory

import batch
import publish
import replay
import sizing


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream, strict=True))


class CalculatorTests(unittest.TestCase):
    def test_comparable_charges_from_published_inventories(self):
        samples = read_csv(Path(__file__).with_name("calculator-checks.csv"))
        catalog = publish.CAT / "cost-rates.csv"
        date = replay.snapshot_date(catalog)
        self.assertEqual(len(samples), 21)
        self.assertEqual(len({sample["Path"] for sample in samples}), 15)
        job = {}
        for sample in samples:
            case, size = sample["Path"], sample["Size"]
            services = sample["Service"].split(" + ")
            inventory = publish.ROOT / case / publish.DETAIL.parent / "inventory.csv"
            records = []
            for row in read_csv(inventory):
                if row["ServiceId"] in services:
                    self.assertEqual(row["ScenarioName"], case)
                    self.assertEqual(row["Region"], sample["Region"])
                    updated = sizing.resized(row, size)
                    updated["ResourceId"] = size + "/" + row["ResourceId"]
                    records.append({"data": updated})
            self.assertCountEqual([r["data"]["ServiceId"] for r in records], services, case)
            key = f"{case}/{size}/{sample['Service']}"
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
                product = Decimal(sample["CalculatorProductUSD"])
                expected = Decimal(sample["ComparableUSD"])
                self.assertGreaterEqual(product, expected)
                if product != expected:
                    self.assertIn("Excluded", sample["Notes"])


if __name__ == "__main__":
    unittest.main()
