"""Historical and current offline schedules must never be mixed in a comparison."""

import json
import sys
import unittest
from decimal import Decimal
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import batch
import publish
import replay
import scenarios


class SnapshotTests(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.catalog = self.root / "catalog/cost-rates.csv"
        self.catalog.parent.mkdir()
        self.metadata = self.catalog.with_name("cost-estimates.csv")
        self.metadata.write_text(
            f"Path,Snapshot\ncopy,2000-01-01\n{batch.PILOT},{batch.PILOT_DATE}\n",
            encoding="utf-8",
        )
        rate = {
            "serviceName": "Azure Data Factory v2",
            "productName": "Azure Data Factory v2",
            "skuName": "Cloud",
            "meterName": "Cloud Data Movement",
            "armRegionName": "eastus2",
            "type": "Consumption",
            "currencyCode": "USD",
            "unitOfMeasure": "1 Hour",
            "tierMinimumUnits": 0,
            "meterId": "fictional",
            "effectiveStartDate": "2000-01-01",
            "effectiveEndDate": "2000-01-02",
            "unitPrice": 1,
        }
        later = dict(rate, effectiveStartDate="2000-01-02", effectiveEndDate="", unitPrice=2)
        batch.write_csv(self.catalog, [rate, later])
        self.item = {
            "ServiceId": "Starter_AzureCopy",
            "ResourceId": "copy/factory",
            "ScenarioName": "copy",
            "Region": "eastus2",
            "Currency": "USD",
            "Quantity": 4,
            "Notes": "Example. Four copy hours.",
        }

    def test_all_sizes_use_the_snapshot_and_pilot_keeps_its_own_date(self):
        record = {"data": self.item, "basis": "example"}
        mapping = {"copy": {"group": "Starter", "used": [], "records": [record]}}
        run = self.root / "published"
        batch.price(mapping, run, self.catalog, as_of="2000-01-01")
        publish.check(run, mapping, self.catalog, as_of="2000-01-01")
        with patch.object(batch, "price", wraps=batch.price) as price:
            comparison = scenarios.compare(mapping, self.catalog, "2000-01-01")
        self.assertEqual(
            [call.kwargs["as_of"] for call in price.call_args_list],
            ["2000-01-01", batch.PILOT_DATE, batch.PILOT_DATE],
        )
        rows = {row["Path"]: row for row in comparison}
        self.assertEqual(rows[batch.PILOT]["Snapshot"], batch.PILOT_DATE)
        self.assertEqual(rows["copy"]["Snapshot"], "2000-01-01")
        self.assertEqual(
            [rows["copy"][size + "_Month"] for size in ("S", "M", "L", "XL")],
            ["1.00", "4.00", "16.00", "40.00"],
        )

    def test_replay_date_defaults_and_explicit_override(self):
        def invoke(name, *options):
            inventory = self.root / "in.csv"
            batch.write_csv(inventory, [self.item])
            argv = ["replay.py", str(inventory), str(self.root / (name + ".xlsx")), *options]
            with (
                patch.object(replay, "ROOT", self.root),
                patch.object(sys, "argv", argv),
                patch("builtins.print"),
            ):
                replay.main()
            (rows,) = self.root.glob(name + "-*/rows.json")
            return json.loads(rows.read_text(encoding="utf-8"))["rows"][0]["totalMonthlyCost"]

        self.assertEqual(invoke("published"), 4)
        self.assertEqual(invoke("override", "--as-of", "2000-01-02"), 8)
        custom = self.root / "private.csv"
        custom.write_bytes(self.catalog.read_bytes())
        self.assertEqual(invoke("current", "--catalog", str(custom)), 8)
        self.assertEqual(invoke("historic", "--catalog", str(custom), "--as-of", "2000-01-01"), 4)

    def test_open_ended_revisions_follow_the_estimator_regardless_of_row_order(self):
        early, late = publish.rates(self.catalog)
        early["effectiveEndDate"] = ""
        for order, prices in enumerate(([late, early], [early, late])):
            with self.subTest(order=order):
                batch.write_csv(self.catalog, prices)
                self.assertEqual(publish.snapshot_rates(self.catalog, None), prices)
                run = self.root / f"run{order}"
                mapping = {"copy": {"records": [{"data": self.item}]}}
                batch.price(mapping, run, self.catalog, as_of="2000-01-03")
                (kept,) = publish.check(run, mapping, self.catalog, as_of="2000-01-03")
                self.assertEqual(kept["unitPrice"], "2")
                self.assertEqual(kept["effectiveStartDate"], "2000-01-02")
                with self.assertRaises(ValueError):
                    publish.check(run, mapping, self.catalog, as_of="2000-01-01")

    def test_incomplete_revisions_cannot_reuse_an_old_band_or_leak_into_the_export(self):
        early, late = publish.rates(self.catalog)
        early["effectiveEndDate"] = ""
        tier = dict(early, tierMinimumUnits="10", unitPrice="0.5")
        batch.write_csv(self.catalog, [early, tier, late])
        self.assertEqual(len(publish.snapshot_rates(self.catalog, "2000-01-01")), 2)
        with self.assertRaises(ValueError):
            publish.snapshot_rates(self.catalog, "2000-01-03")

        # Keep the same display label but separate IDs. Only one complete
        # schedule should survive and supply the checked run.
        mapping = {"copy": {"records": [{"data": self.item}]}}
        run = self.root / "good"
        batch.write_csv(self.catalog, [late])
        batch.price(mapping, run, self.catalog, as_of="2000-01-03")
        invalid = [dict(rate, skuId="incomplete", meterId="other") for rate in (early, tier, late)]
        unrelated = dict(late, skuId="unused", meterId="another")
        batch.write_csv(self.catalog, [*invalid, unrelated, dict(late, skuId="")])
        (kept,) = publish.check(run, mapping, self.catalog, as_of="2000-01-03")
        self.assertEqual(kept["meterId"], "fictional")

    def test_json_price_digits_survive_revision_selection(self):
        early, late = publish.rates(self.catalog)
        early["effectiveEndDate"] = ""
        late["unitPrice"] = "price-placeholder"
        data = json.dumps({"Items": [late, early]}).replace(
            '"price-placeholder"', "0.1234567890123456789"
        )
        path = self.root / "prices.json"
        path.write_text(data, encoding="utf-8")
        (kept,) = publish.snapshot_rates(path, "2000-01-02")
        self.assertEqual(Decimal(kept["unitPrice"]), Decimal("0.1234567890123456789"))

    def test_never_guess_a_mixed_or_missing_snapshot(self):
        with patch.object(replay, "ROOT", self.root):
            for metadata in (
                "Path,Snapshot\n",
                "Path,Snapshot\na,\n",
                "Path,Snapshot\na,2000-01-01\nb,2000-02-01\n",
            ):
                self.metadata.write_text(metadata, encoding="utf-8")
                with self.assertRaises(ValueError):
                    replay.snapshot_date(self.catalog)
            pilot = self.root / batch.PILOT / "examples/cost-estimate/retail.csv"
            self.assertEqual(replay.snapshot_date(pilot), batch.PILOT_DATE)
            self.assertIsNone(replay.snapshot_date(self.root / "other.csv"))


if __name__ == "__main__":
    unittest.main()
