"""Exercise quota boundaries, service-specific billing periods and checked-in Terraform scope."""

import io
import json
import unittest
from decimal import Decimal as D
from pathlib import Path
from unittest.mock import patch

import messaging_workloads as m


class MessagingTests(unittest.TestCase):
    def test_comparisons_match_the_guide(self):
        guide = Path(__file__).with_name("MESSAGING.md").read_text(encoding="utf-8")
        for result, row, expected in (
            (m.pubsub([(20, 20_000)] * 30), "20 | 20,000", ["0", "48.30"]),
            (m.pubsub([(1000, 2_000_000)] * 30), "1,000 | 2,000,000", [None, "78.30"]),
            (m.notifications(500, 1_000_000), "500 | 1,000,000", ["0", "10", "200"]),
            (
                m.notifications(200_000, 110_000_000),
                "200,000 | 110,000,000",
                [None, "110", "1,125"],
            ),
            (m.iot(2, 10_000), "2 | 10,000", ["0.644", "0", "0"]),
            (m.iot(100, 600_000), "100 | 600,000", ["46.85478", "39.91698", "67.2476"]),
        ):
            with self.subTest(source=result["source"], quantities=row):
                self.assertEqual(
                    [p["usd"] for p in result["plans"].values()],
                    [D(v.replace(",", "")) if v else None for v in expected],
                )
                cells = " | ".join(v or "Over limit" for v in expected)
                self.assertIn(f"| {row} | {cells} |", guide)

    def test_pubsub_quota_resets_each_day_and_scales_only_on_standard(self):
        for day in ((21, 20_000), (20, 20_001)):
            self.assertIsNone(m.pubsub([day])["plans"]["Free_F1"]["usd"])
        for units in (1, 2, 5, 10, 20, 50, 100):
            with self.subTest(units=units):
                peak = units * 1000
                days = [(0, 0), (peak, units * 1_000_000 + 1)]
                result = m.pubsub(days, units)["plans"]["Standard_S1"]
                self.assertEqual(result["overageMessages"], 1)
                self.assertEqual(result["daysWithOverage"], 1)
                self.assertEqual(result["usd"], D("1.61") * units * 2 + D("0.000001"))
                self.assertIsNone(m.pubsub([(peak + 1, 0)], units)["plans"]["Standard_S1"]["usd"])

    def test_notifications_registration_and_push_limits_are_independent(self):
        for sku, cap in (("Free", 500), ("Basic", 200_000), ("Standard", 10_000_000)):
            self.assertIsNotNone(m.notifications(cap, 1)["plans"][sku]["usd"])
            self.assertIsNone(m.notifications(cap + 1, 1)["plans"][sku]["usd"])
        self.assertIsNone(m.notifications(500, 1_000_001)["plans"]["Free"]["usd"])

    def test_notification_tiers_are_marginal_and_per_subscription(self):
        for count, basic, standard in (
            (10_000_000, "10", "200"),
            (10_000_001, "10.000001", "200.000010"),
            (100_000_000, "100", "1100"),
            (100_000_001, "100.000001", "1100.0000025"),
        ):
            offers = m.notifications(1000, count)["plans"]
            self.assertEqual(offers["Basic"]["usd"], D(basic))
            self.assertEqual(offers["Standard"]["usd"], D(standard))
        # Microsoft's example combines five and nine million pushes in two Basic namespaces.
        # Our one-namespace comparison has the same overage with just one base fee.
        basic = m.notifications(1000, 14_000_000)["plans"]["Basic"]
        self.assertEqual([line["usd"] for line in basic["meters"]], [10, 4])

    def test_iot_free_devices_earn_grants_and_overage_is_per_thousand(self):
        self.assertTrue(all(p["usd"] == 0 for p in m.iot(0, 0)["plans"].values()))
        for sku, pool, price in (
            ("ST0", 800, "0.07"),
            ("ST1", 10_000, "0.015"),
            ("ST2", 60_000, "0.015"),
        ):
            self.assertEqual(m.iot(2, pool)["plans"][sku]["usd"], 0)
            self.assertEqual(m.iot(2, pool + 1)["plans"][sku]["usd"], D(price) / 1000)
        single = m.iot(1, 11_000)["plans"]["ST1"]
        self.assertIsNone(single["usd"])
        self.assertEqual(single["usdRange"], (D("0.015"), D("0.09")))
        fleet = m.iot(200_000, 0)
        self.assertEqual(fleet["billedDeviceHours"], 199_998 * 730)
        self.assertEqual(fleet["plans"]["ST1"]["usd"], 199_998 * 730 * D("0.000537"))

    def test_counts_must_be_valid(self):
        for func, args in (
            (m.pubsub, ([],)),
            (m.pubsub, ([(1, 1)], 3)),
            (m.pubsub, ([(1,)],)),
            (m.pubsub, ([(True, 1)],)),
            (m.notifications, (-1, 0)),
            (m.notifications, (500, 1.5)),
            (m.iot, (0, 1)),
            (m.iot, (200_001, 1)),
        ):
            with self.subTest(inputs=args), self.assertRaises(ValueError):
                func(*args)

    def test_review_changed_terraform_capacity_links_and_tiers(self):
        for case, filename, kind, field, value, run in (
            (m.PUBSUB, "webpubsub.tf", "web_pubsub", "capacity", 2, lambda: m.pubsub([(1, 1)])),
            (
                m.HUBS,
                "azure-notification-hubs.tf",
                "notification_hub",
                "namespace_name",
                "other",
                lambda: m.notifications(1, 1),
            ),
            (m.IOT, "iotcentral.tf", "iotcentral_application", "sku", "ST0", lambda: m.iot(2, 0)),
        ):
            files = m.inventory.parse(case + "/terraform")
            for block in files[filename]["resource"]:
                if "azurerm_" + kind in block:
                    block["azurerm_" + kind]["main"][field] = value
            with (
                self.subTest(source=case),
                patch.object(m.inventory, "parse", return_value=files),
                self.assertRaisesRegex(ValueError, field),
            ):
                run()

    def test_incomplete_expired_or_duplicated_schedules_need_review(self):
        for mutation in ("duplicate", "expire", "remove"):
            catalog = m.prices.Catalog(supplemental=m.RATES)
            rows = catalog.rates["eastus2", "Standard Pushes", "1M"]
            if mutation == "duplicate":
                rows.append(rows[0])
            elif mutation == "expire":
                rows[-1]["effectiveEndDate"] = m.SNAPSHOT
            else:
                rows.pop()
            with (
                patch.object(m.prices, "Catalog", return_value=catalog),
                self.assertRaisesRegex(ValueError, "Standard Pushes"),
            ):
                m.notifications(1, 1)

    def test_cli_returns_decimal_strings_and_separate_day_totals(self):
        argv = [
            "messaging_workloads.py",
            "pubsub",
            "--day",
            "0",
            "0",
            "--day",
            "2",
            "2000000",
            "--repeat",
            "15",
        ]
        with patch("sys.argv", argv), patch("sys.stdout", new_callable=io.StringIO) as out:
            m.main()
        result = json.loads(out.getvalue())
        self.assertEqual(result["days"], 30)
        self.assertEqual(D(result["plans"]["Standard_S1"]["usd"]), D("63.30"))


if __name__ == "__main__":
    unittest.main()
