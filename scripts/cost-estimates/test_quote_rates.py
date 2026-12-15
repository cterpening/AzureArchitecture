"""Offline public schedules and simulated Azure verification for incremental quotes."""

import json
import unittest
from datetime import UTC, datetime, timedelta
from decimal import Decimal as D
from decimal import localcontext
from unittest.mock import patch

import quote_rates as quotes
import rate_watch

LOG = ("ec00a25a-ab14-4b7b-a94f-66581f123295", "eastus2", "1 GB")
PUSH = ("5d392d84-c8d6-45d4-a758-790ed34f49c7", "eastus2", "1M")
VAULT = ("0f824807-2376-435c-95c9-f992b67a07b0", "eastus2", "10K")
RETENTION = ("cbdc2b70-dd7e-4840-bb94-e314bfa53828", "eastus2", "1 GB/Month")
WHEN = datetime(2026, 12, 15, tzinfo=UTC)


class QuoteRateTests(unittest.TestCase):
    def setUp(self):
        self.client = self.enterContext(patch.object(rate_watch, "RetailClient"))
        self.fetch = self.client.return_value.fetch
        self.clock = self.enterContext(patch.object(quotes, "_now", return_value=WHEN))
        self.book = quotes.RateBook()
        (self.pinned,) = [b for b in rate_watch.load_schedules() if b[0]["meterId"] == PUSH[0]]
        self.live = [
            dict(row, retailPrice=row["unitPrice"]) for _, row in sorted(self.pinned.items())
        ]

    def test_three_sources_with_traceable_billing_units(self):
        for key, amount, prior, usd, source in (
            (LOG, "6.75", D("4.25"), "16.56", "catalog/cost-rates.csv"),
            (RETENTION, 25, 0, "3", "scripts/cost-estimates/pilots/fixtures/retention-rates.csv"),
            (PUSH, 110, 0, "925", "scripts/cost-estimates/optional-rates.csv"),
        ):
            row = self.book.price(*key, amount, prior=prior)
            self.assertIsInstance(row["usd"], D)
            self.assertEqual(row.pop("usd"), D(usd))
            self.assertEqual(tuple(row[k] for k in ("meterId", "region", "unit")), key)
            self.assertEqual((row["snapshot"], row["source"]), ("2026-12-13", source))
            self.assertFalse(row["liveVerified"])
            self.assertIsNone(row["checkedAt"])
            self.assertEqual(json.loads(json.dumps(row)), row)
            self.assertEqual(sum(D(t["quantity"]) for t in row["tiers"]), D(amount))
            self.assertEqual(sum(D(t["usd"]) for t in row["tiers"]), D(usd))
        self.client.assert_not_called()

    def test_incremental_tiers_handle_prior_consumption_and_boundaries(self):
        for amount, prior, expected in (
            (0, 10, "0"),
            (10, 0, "0"),
            (1, 10, "10"),
            (90, 10, "900"),
            (1, 100, "2.5"),
            ("1", "99.75", "4.375"),
            ("101", "9", "925"),
        ):
            result = self.book.price(*PUSH, amount, prior)
            self.assertEqual(result["usd"], D(expected))
        with localcontext() as context:
            context.prec = 4
            result = self.book.price(*LOG, D("0.000000012345"), D("99999999999999999999"))
            self.assertEqual(result["usd"], D("0.00000003407220"))
        with self.assertRaises(quotes.RateError):
            self.book.price(*LOG, 1, D("1E+150"))

    def test_event_ingress_and_hot_blob_reads_in_retail_units(self):
        # Same 1,000 operations, two different retail billing units.
        for meter, unit, scale, sku, expected in (
            ("d0a685ee-f093-4c5c-ba76-3ec342a75de7", "1M", 1_000_000, "Standard", "0.000028"),
            ("c12cb4fa-c6cf-4972-98c0-eb65115d669d", "10K", 10_000, "Hot LRS", "0.0004"),
        ):
            row = self.book.price(meter, "eastus2", unit, D(1000) / scale)
            self.assertEqual((row["skuName"], row["usd"]), (sku, D(expected)))
            self.assertEqual(row["source"], "scripts/cost-estimates/optional-rates.csv")
            with self.assertRaises(quotes.RateError):
                self.book.price(meter, "eastus2", "1", 1000)

    def test_shared_id_requires_an_exact_sku(self):
        with self.assertRaisesRegex(quotes.RateError, "Ambiguous"):
            self.book.price(*VAULT, 1)
        for sku, name in (("DZH318Z0BQG0/001K", "Premium"), ("DZH318Z0BQG0/002R", "Standard")):
            row = self.book.price(*VAULT, "0.01", sku_id=sku)
            self.assertEqual((row["skuId"], row["skuName"], row["usd"]), (sku, name, D("0.0003")))
        with self.assertRaises(quotes.RateError):
            self.book.price(*VAULT, 1, sku_id="DZH318Z0BQG0/001M")

    def test_unresolved_or_bad_inputs_never_call_azure(self):
        book = quotes.RateBook(live=True)
        for key in (
            (None, *LOG[1:]),
            ("not-a-meter", *LOG[1:]),
            (LOG[0], "eastus", "1 GB"),
            (LOG[0], "eastus2", "GB"),
            (LOG[0], [], "1 GB"),
        ):
            with self.assertRaises(quotes.RateError):
                book.price(*key, 0)
        for bad in (True, 1.5, -1, "-1", None, "", "1_000", "1 GB", D("NaN"), D("Infinity")):
            with self.assertRaises(quotes.RateError):
                book.price(*LOG, bad)
            with self.assertRaises(quotes.RateError):
                book.price(*LOG, 1, prior=bad)
        with self.assertRaises(quotes.RateError):
            quotes.RateBook(live="yes")
        self.client.assert_not_called()

    def test_invalid_snapshot_is_never_a_free_quote(self):
        base = self.pinned[0]
        for bands in (
            [{0: base}],
            [self.pinned, self.pinned],
            [{**self.pinned, 0: dict(base, productId="wrong")}],
            [{**self.pinned, 10: dict(self.pinned[10], unitPrice=D(0))}],
            [{**self.pinned, 0: dict(base, effectiveEndDate=WHEN - timedelta(days=2))}],
        ):
            with patch.object(rate_watch, "load_schedules", return_value=bands):
                with self.assertRaises(quotes.RateError):
                    quotes.RateBook(live=True).price(*PUSH, 1)
        with patch.object(rate_watch, "load_schedules", side_effect=ValueError("private-path")):
            with self.assertRaises(quotes.RateError) as error:
                quotes.RateBook()
            self.assertNotIn("private-path", str(error.exception))
        self.client.assert_not_called()

    def test_live_requests_only_public_ids_and_rechecks_after_cache_expiry(self):
        self.fetch.return_value = self.live
        book = quotes.RateBook(live=True)
        for n in (0, 12345):
            row = book.price(*PUSH, n, prior="99.75")
            self.assertTrue(row["liveVerified"])
            self.assertEqual(row["checkedAt"], WHEN.isoformat())
        self.fetch.assert_called_once_with(PUSH[1], [PUSH[0]])
        self.clock.return_value = WHEN + timedelta(minutes=5)
        self.fetch.side_effect = TimeoutError("private-path")
        with self.assertRaisesRegex(quotes.RateError, "unavailable") as error:
            book.price(*PUSH, 12345)
        self.assertNotIn("private-path", str(error.exception))
        self.assertEqual(self.fetch.call_count, 2)

    def test_live_drift_or_incomplete_pages_never_return_snapshot_prices(self):
        first, second, last = self.live
        for rows in (
            [],
            [first, second],
            [first, second, dict(last, unitPrice=D("2.51"))],
            [first, second, dict(last, retailPrice=D("2.4"))],
            [first, second, dict(last, skuId="new")],
            [first, second, dict(last, unitOfMeasure="1K")],
            [first, second, dict(last, armRegionName="eastus")],
            [first, second, dict(last, effectiveEndDate=WHEN)],
            [*self.live, dict(first, effectiveStartDate=WHEN)],
            [*self.live, dict(last, unitPrice=D(3))],
        ):
            self.fetch.return_value = rows
            with self.assertRaises(quotes.RateError):
                quotes.RateBook(live=True).price(*PUSH, 1)

        def incomplete():
            yield from self.live
            raise TimeoutError("second page")

        self.fetch.return_value = incomplete()
        book = quotes.RateBook(live=True)
        with self.assertRaisesRegex(quotes.RateError, "unavailable"):
            book.price(*PUSH, 110)
        self.fetch.return_value = self.live
        self.assertEqual(book.price(*PUSH, 110)["usd"], D("925"))
