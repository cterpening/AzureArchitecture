"""Replay the native Terraform example comparison and its separate calculator evidence."""

import unittest
from decimal import Decimal
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import batch
import calculator_coverage as checks
import example_prices as examples
import independent_prices
import inventory
import publish
import replay
import sizing


class ExamplePriceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.examples = examples.examples()

    def test_all_examples_and_sizes_match_the_public_report(self):
        report = list(examples.report(self.examples))
        self.assertEqual(report, checks.read_csv(examples.REPORT))
        self.assertEqual(len(self.examples), 115)
        self.assertEqual(len({case for case, _ in self.examples}), 108)
        self.assertEqual(len(report), len(self.examples) * 4)
        self.assertEqual(sum(int(r["PricedRows"]) for r in report), 1988)
        guide = examples.GUIDE.read_text(encoding="utf-8")
        self.assertEqual(examples.refresh_summary(guide, report), guide)
        self.assertEqual(sum(bool(r["ChangedServices"]) for r in report), 17 * 4)
        self.assertEqual(sum(r["Status"] == "Blocked" for r in report), 2 * 4)
        for row in report:
            priced = int(row["PricedRows"])
            self.assertEqual(
                priced,
                sum(
                    int(row[k])
                    for k in ("CalculatorMatchedRows", "CalculatorDifferentRows", "RetailOnlyRows")
                ),
            )
            for k in ("DailyUSD", "MonthlyUSD", "AnnualUSD"):
                self.assertEqual(bool(row[k]), priced > 0)
            if not row["ChangedServices"]:
                self.assertEqual(row["DefaultMonthlyUSD"], row["MonthlyUSD"])
            self.assertTrue((inventory.ROOT / row["Source"]).is_file())

    def test_override_and_named_inputs_remain_separate(self):
        def services(case, name="terraform"):
            _, rows = self.examples[case, name + ".tfvars.example"]
            return [r["ServiceId"] for r in rows]

        agent = "ai-ml/azure-ai-foundry-agent-baseline"
        self.assertIn("Starter_MiniInput", {r["ServiceId"] for r in checks.inventory(agent)})
        self.assertNotIn("Starter_MiniInput", services(agent))
        fabric = "data/microsoft-fabric-analytics"
        self.assertEqual(services(fabric).count("Starter_LakeHotLRS"), 2)
        self.assertEqual(
            sum(r["ServiceId"] == "Starter_LakeHotLRS" for r in checks.inventory(fabric)), 1
        )
        _, mlops = self.examples["ai-ml/mlops-v2", "terraform.tfvars.example"]
        self.assertEqual(
            [r["SkuOrTier"] for r in mlops if r["ServiceId"] == "Containers_ACR"], ["Basic"]
        )
        netapp = "storage/azure-netapp-files"
        for name in ("sql-server", "producer-export", "object-bucket"):
            self.assertEqual(
                services(netapp, "oracle").count("Storage_NetAppFiles"),
                services(netapp, name).count("Storage_NetAppFiles") + 1,
            )
        self.assertIn("Starter_Embedding", services("ai-ml/basic-foundry-chat", "conversation"))
        for filename in ("terraform.tfvars", "../local.tfvars.example"):
            with self.assertRaises(ValueError):
                inventory.extract(agent, agent, {}, example_override=filename)

    def test_additional_observations_are_distinct_and_reproducible(self):
        published = {
            checks.signature(rows)
            for _, _, entries in checks.classified()
            for _, _, rows in entries
        }
        examples.observations(self.examples)
        alternate = {
            checks.signature(group)
            for _, rows in self.examples.values()
            for size in sizing.FACTORS
            for _, group in checks.billing_groups(rows, size)
        } - published
        recorded = set()
        for sample in checks.read_csv(examples.CHECKS):
            _, rows = self.examples[sample["Path"], sample["Example"]]
            group = checks.selected_rows(sample, rows)
            self.assertNotIn(checks.signature(group), published)
            recorded.add(checks.signature(group))
            self.assertTrue(sample["Configuration"] and sample["ComparableAnnualUSD"])
            with self.assertRaises(ValueError):
                examples.verify_quote(Decimal("9999999"), sample)
        self.assertEqual(recorded, alternate)

    def test_full_replay_of_example_inputs(self):
        schedules = publish.CAT / "cost-rates.csv"
        instant = replay.snapshot_date(schedules)
        self.assertTrue(instant)
        catalog = independent_prices.Catalog(supplemental=examples.RATES)
        job = {}
        for (case, name), (_, rows) in self.examples.items():
            for size in sizing.FACTORS:
                key = f"{case}/{name}/{size}"
                records = []
                for row in rows:
                    # Size the original address before giving this replay a unique ID.
                    data = sizing.resized(row, size)
                    data["ResourceId"] = f"{name}/{size}/" + data["ResourceId"]
                    data["ScenarioName"] = key
                    records.append({"data": data})
                job[key] = {"records": records}
        with (
            TemporaryDirectory() as temp,
            patch("httpx.Client.send", side_effect=AssertionError("Expected offline pricing")),
        ):
            combined = Path(temp) / "rates.csv"
            batch.write_csv(
                combined,
                checks.read_csv(schedules) + checks.read_csv(examples.RATES),
                publish.PRICE_FIELDS,
            )
            batch.price(job, temp, combined, as_of=instant)
            used = publish.check(Path(temp), job, combined, as_of=instant)
            self.assertTrue(
                {r["meterId"] for r in checks.read_csv(examples.RATES)}
                <= {r["meterId"] for r in used}
            )
        for item in job.values():
            for record in item["records"]:
                data = record["data"]
                self.assertAlmostEqual(
                    record["result"]["totalMonthlyCost"],
                    catalog.monthly(data),
                    delta=Decimal("1e-9"),
                    msg=data["ResourceId"],
                )
