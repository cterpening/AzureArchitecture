"""Check separate retention assumptions against sample amounts and the priced inventories."""

import unittest
from itertools import pairwise
from types import SimpleNamespace

import retention_review

from pilots import message_sizes, retention


class RetentionTests(unittest.TestCase):
    def test_workspace_grant_is_independent_of_ingestion_grant(self):
        for days in (30, 31):
            self.assertEqual(retention.estimate("eastus2", "10", days, 31)["monthlyUSD"], "0.00")
        r = retention.estimate("eastus2", "10", 90, 31)
        self.assertEqual((r["paidDays"], r["monthlyUSD"]), (59, "2.33"))
        self.assertEqual(retention.estimate("eastus2", "10", 90, 90)["monthlyUSD"], "0.00")
        self.assertEqual(retention.estimate("eastus2", "2.5", 90, 31)["monthlyUSD"], "0.58")
        self.assertEqual(retention.estimate("westus2", "10", 90, 31)["monthlyUSD"], "1.94")
        self.assertEqual(retention.estimate("eastus", "10", 90, 31)["monthlyUSD"], "1.94")
        self.assertEqual(retention.estimate("eastus2", "10", 365, 90)["monthlyUSD"], "10.85")

    def test_unreviewed_inputs_stay_unpriced(self):
        for region, volume, days, included in [
            ("eastus2", "", 90, 31),
            ("eastus2", "-1", 90, 31),
            ("eastus2", "NaN", 90, 31),
            ("eastus2", "5", 731, 31),
            ("eastus2", "5", 90, 30),
            ("unknown", "5", 90, 31),
        ]:
            with self.assertRaises(ValueError):
                retention.estimate(region, volume, days, included)

    def test_incompatible_pooled_workspace_settings_require_review(self):
        case = "test"
        row = {
            "ResourceId": "test/a+b",
            "Region": "eastus2",
            "Currency": "USD",
            "SkuOrTier": "Pay-As-You-Go",
        }
        a, b = [
            {
                "address": address,
                "count": 1,
                "region": "eastus2",
                "type": retention_review.WORKSPACE,
                "attrs": {"retention_in_days": 30, "sku": "PerGB2018"},
            }
            for address in ("a", "b")
        ]
        self.assertEqual(retention_review.check_settings(case, row, [a, b], [])[0], 30)
        b["attrs"]["retention_in_days"] = 90
        with self.assertRaises(ValueError):
            retention_review.check_settings(case, row, [a, b], [])
        with self.assertRaises(ValueError):
            retention_review.check_settings(case, row, [a], [])

    def test_review_includes_all_extended_examples_on_disk(self):
        checked, rows = retention_review.screen()
        self.assertGreaterEqual(checked, len(rows))
        self.assertEqual(
            retention_review.render(rows), retention_review.REPORT.read_text(encoding="utf-8")
        )
        for row in rows:
            self.assertTrue((retention_review.inventory.ROOT / row["Source"]).is_file())
        by_case = {r["Path"]: r for r in rows}
        self.assertEqual(by_case["devops/azure-monitor-logs"]["InteractiveDays"], 90)
        self.assertEqual(by_case["security/pim"]["InteractiveDays"], 365)

    def test_message_text_uses_actual_adapter_and_keeps_embedding_independent(self):
        # Character counts exercise the path without downloading any vocabulary.
        counter = SimpleNamespace(name="characters", encode_ordinary=list)
        rows = message_sizes.measure(counter, counter)["inputTokensByCall"]
        self.assertEqual([r["priorTurns"] for r in rows], list(range(5)))
        self.assertEqual({r["embedding"] for r in rows}, {len(message_sizes.QUERY)})
        for label in ("selector", "specialist"):
            for previous, current in pairwise(rows):
                self.assertGreater(current[label], previous[label])
