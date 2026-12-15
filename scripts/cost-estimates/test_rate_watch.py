"""Exercise the live and offline paths without network access or wall-clock assumptions."""

import csv
import hashlib
import io
import json
import unittest
from collections import defaultdict
from contextlib import redirect_stdout
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.parse import parse_qs, urlsplit

import rate_watch as watch

ROW = {
    "armRegionName": "Zone 1",
    "currencyCode": "USD",
    "type": "Consumption",
    "serviceName": "Example",
    "productName": "Example product",
    "skuName": "Standard",
    "armSkuName": "",
    "productId": "product",
    "skuId": "product/0001",
    "meterId": "12345678-1234-1234-1234-123456789abc",
    "meterName": "Example transfer",
    "unitOfMeasure": "1 GB",
    "tierMinimumUnits": "0",
    "unitPrice": "0.00000013",
    "effectiveStartDate": "2026-01-01T00:00:00Z",
    "effectiveEndDate": "",
}
LIVE = {**ROW, "retailPrice": ROW["unitPrice"]}

PINNED_SHA256 = {
    "scripts/cost-estimates/example-rates.csv": (
        "25814a41dc14b5e67a6bca9b74b1f8302b1790d193a7e215e769bc8c75510f13"
    ),
    "catalog/cost-rates.csv": "84efe4764699ecbf64259afab204760bb0213ca23b9dbff4d09569b9ecf245e1",
    "web/signalr-realtime/examples/cost-estimate/retail.csv": (
        "e00a54cc50bb89fa450c32ffd6562c26bac8d69997371054cc8a378dce9075b5"
    ),
    "scripts/cost-estimates/usage-rates.csv": (
        "ffd16c2fb880118609a678c0a0e06006e7d754da1288d2f1ac80fea7f6ae2950"
    ),
    "scripts/cost-estimates/optional-rates.csv": (
        "bee7fe92a68c79dd724e8916b10d2d217243703f50c81b657bbaafbf7b253039"
    ),
    "scripts/cost-estimates/pilots/fixtures/replication-rates.csv": (
        "4b6e44ff797318742de56f634d27436d2b8157d4bc5fa1d9a9ed07fad08286a2"
    ),
    "scripts/cost-estimates/pilots/fixtures/retention-rates.csv": (
        "67d0b0e915076a7b3cd255f248540f6ffdb748bba60449df9f1295dd4538c1ab"
    ),
}


def snapshot_digests():
    """Hash exact rates per file, independent of CSV formatting and row order."""
    records = defaultdict(list)
    for bands in watch.load_schedules():
        for tier, row in bands.items():
            records[row["source"]].append(
                (
                    *(row[k] for k in (*watch.IDENTITY, *watch.METADATA, "unitOfMeasure")),
                    tier.as_integer_ratio(),
                    row["unitPrice"].as_integer_ratio(),
                    row["effectiveStartDate"].isoformat(),
                    row["effectiveEndDate"].isoformat() if row["effectiveEndDate"] else "",
                )
            )
    return {
        source: hashlib.sha256(json.dumps(sorted(rows)).encode()).hexdigest()
        for source, rows in records.items()
    }


class TestPublishedRates(unittest.TestCase):
    def test_pinned_files_include_all_meters_and_tiers(self):
        actual = snapshot_digests()
        self.assertEqual(actual.keys(), PINNED_SHA256.keys())
        for source, expected in PINNED_SHA256.items():
            with self.subTest(source=source):
                self.assertEqual(actual[source], expected, "Review rate changes per RATE_WATCH.md")


def payload(items, link=None):
    data = {"BillingCurrency": "USD", "Items": items, "NextPageLink": link}
    return io.BytesIO(json.dumps(data).encode())


class TestRateWatch(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(TemporaryDirectory()))
        self.enterContext(patch.object(watch, "ROOT", self.root))
        self.enterContext(patch.object(watch, "SOURCES", ("rates.csv",)))
        self.sleep = self.enterContext(patch.object(watch.time, "sleep"))
        self.opener = self.enterContext(patch.object(watch, "build_opener")).return_value
        self.write(ROW)

    def write(self, *rows, name="rates.csv"):
        with (self.root / name).open("w", newline="", encoding="utf-8") as stream:
            writer = csv.DictWriter(stream, fieldnames=list(ROW))
            writer.writeheader()
            writer.writerows(rows)

    def check(self, *args, code=0, day="2026-12-14"):
        output = self.root / "reports" / "watch.json"
        with redirect_stdout(io.StringIO()) as stdout:
            actual = watch.main(["--as-of", day, "--json", str(output), *args])
        self.assertEqual(actual, code, stdout.getvalue())
        report = json.loads(output.read_text(encoding="utf-8"))
        self.assertEqual(report["exit_code"], code)
        return report

    def test_offline_expiry_includes_last_calendar_day(self):
        self.write(dict(ROW, effectiveEndDate="2027-01-31T23:59:00Z"))
        self.assertEqual(self.check("--offline", "--warn-days", "47")["counts"], {})
        result = self.check("--offline", "--warn-days", "48")
        self.assertEqual(result["counts"], {"expiring": 1})
        self.assertEqual(result["findings"][0]["line"], 2)
        self.assertEqual(self.check("--offline", day="2027-01-31")["counts"], {"expiring": 1})
        for day, kind in (("2027-02-01", "expired"), ("2025-12-31", "future")):
            self.assertEqual(self.check("--offline", day=day, code=1)["counts"], {kind: 1})
        self.opener.open.assert_not_called()

    def test_end_at_midnight_excludes_both_local_and_live_rates(self):
        end = "2026-12-14T00:00:00Z"
        self.write(dict(ROW, effectiveEndDate=end))
        self.assertEqual(self.check("--offline", code=1)["counts"], {"expired": 1})
        self.opener.open.return_value = payload([dict(LIVE, effectiveEndDate=end)])
        self.assertEqual(self.check(code=1)["counts"], {"expired": 1, "missing": 1})

    def test_bad_files_never_start_network_checks(self):
        for rows in (
            (),
            (ROW, ROW),
            (dict(ROW, currencyCode="EUR"),),
            (dict(ROW, unitPrice="NaN"),),
            (dict(ROW, tierMinimumUnits="1"),),
            (dict(ROW, armRegionName="eastus' or"),),
            (dict(ROW, effectiveStartDate="2026-05-01"),),
            (dict(ROW, effectiveEndDate=ROW["effectiveStartDate"]),),
            (ROW, dict(ROW, tierMinimumUnits="100", effectiveStartDate="2026-05-01T00:00:00Z")),
        ):
            with self.subTest(rows=rows):
                self.write(*rows)
                self.assertIn("rates.csv", self.check(code=2)["error"])
        self.opener.open.assert_not_called()

    def test_digest_catches_deleted_and_changed_rates_but_ignores_formatting(self):
        second = dict(ROW, tierMinimumUnits="100")
        other = dict(ROW, meterName="Other", meterId="00000000-1234-1234-1234-123456789abc")
        self.write(ROW, second, other)
        baseline = snapshot_digests()
        self.write(other, dict(ROW, unitPrice="1.3e-7"), dict(second, tierMinimumUnits="100.00"))
        self.assertEqual(snapshot_digests(), baseline)
        for rows in (
            (ROW, second),
            (ROW, other),
            (ROW, second, dict(other, unitPrice="0.00000014")),
            (ROW, second, dict(other, effectiveStartDate="2026-06-01T00:00:00Z")),
            (ROW, second, dict(other, effectiveEndDate="2027-01-01T00:00:00Z")),
        ):
            self.write(*rows)
            self.assertNotEqual(snapshot_digests(), baseline)

    def test_identical_tiers_in_other_files_cannot_hide_a_missing_tier(self):
        second = dict(ROW, tierMinimumUnits="100")
        self.write(ROW, second, name="extra.csv")
        self.opener.open.return_value = payload([LIVE, dict(LIVE, tierMinimumUnits=100)])
        with patch.object(watch, "SOURCES", ("rates.csv", "extra.csv")):
            result = self.check(code=1)
        self.assertEqual(result["requests"], 1)
        self.assertEqual(result["records"], 3)
        self.assertEqual(result["schedules"], 2)
        self.assertEqual(result["counts"], {"tiers_changed": 1})
        self.assertEqual(result["findings"][0]["source"], "rates.csv")

    def test_redis_requires_the_primary_meter_even_if_the_price_did_not_change(self):
        for product in ("Azure Redis Cache Standard", "Azure Redis Cache Premium"):
            row = dict(ROW, productName=product)
            self.write(row)
            for flag in (True, False, None, "true"):
                self.opener.open.return_value = payload(
                    [dict(LIVE, productName=product, isPrimaryMeterRegion=flag)]
                )
                if flag is True:
                    self.assertEqual(self.check()["counts"], {})
                else:
                    self.assertEqual(self.check(code=1)["counts"], {"nonprimary": 1})
        self.write(ROW)
        self.opener.open.return_value = payload([dict(LIVE, isPrimaryMeterRegion=False)])
        self.assertEqual(self.check()["counts"], {})

    def test_query_retries_pagination_and_shared_ids(self):
        link = watch.ENDPOINT.replace(".com/", ".com:443/") + "?$skip=1000"
        self.opener.open.side_effect = [
            HTTPError(watch.ENDPOINT, 429, "busy", {"Retry-After": "9"}, None),
            payload([dict(LIVE, meterName="Other meter", unitPrice=90)], link),
            payload([dict(LIVE, tierMinimumUnits=0.0, unitPrice=1.3e-7)]),
        ]
        result = self.check()
        self.assertEqual(result["requests"], 3)
        self.sleep.assert_any_call(9)
        first, retry, second = self.opener.open.call_args_list
        self.assertEqual(first, retry)
        self.assertEqual(second.args[0], link)
        query = parse_qs(urlsplit(first.args[0]).query)
        self.assertEqual(query["currencyCode"], ["USD"])
        for condition in (
            "armRegionName eq 'Zone 1'",
            "priceType eq 'Consumption'",
            f"meterId eq '{ROW['meterId']}'",
        ):
            self.assertIn(condition, query["$filter"][0])

    def test_missing_changed_ambiguous_and_inactive_rates(self):
        for rows, expected in (
            ([], "missing"),
            ([dict(LIVE, effectiveStartDate="2027-01-01T00:00:00Z")], "missing"),
            ([dict(LIVE, effectiveEndDate="2026-12-13T23:59:59Z")], "missing"),
            ([dict(LIVE, skuId="other")], "reassigned"),
            ([dict(LIVE, productId="other")], "reassigned"),
            ([dict(LIVE, meterName="other")], "reassigned"),
            ([dict(LIVE, tierMinimumUnits=10)], "tiers_changed"),
            ([dict(LIVE, unitPrice="0.000000130000000000000001")], "price_changed"),
            ([dict(LIVE, retailPrice="0.12")], "price_changed"),
            ([dict(LIVE, unitOfMeasure="10 GB")], "units_changed"),
            ([dict(LIVE, effectiveEndDate="2028-01-31T23:59:00Z")], "metadata_changed"),
            ([LIVE, dict(LIVE, unitPrice="0.12")], "ambiguous"),
        ):
            with self.subTest(expected=expected):
                self.opener.open.return_value = payload(rows)
                self.assertEqual(self.check(code=1)["counts"], {expected: 1})

    def test_latest_active_price_wins(self):
        self.opener.open.return_value = payload(
            [
                dict(LIVE, effectiveStartDate="2026-12-14T00:00:00Z", unitPrice="1.2"),
                dict(LIVE, effectiveStartDate="2026-12-15T00:00:00Z", unitPrice="3"),
                LIVE,
            ]
        )
        result = self.check(code=1)
        self.assertEqual(result["counts"], {"metadata_changed": 1, "price_changed": 1})
        self.assertIn("unit 1.2", result["findings"][0]["detail"])

    def test_new_revision_cannot_keep_an_older_active_tier(self):
        # The latest base tier alone matches the file. The older open-ended tier
        # still makes that revision ambiguous, even if it is missing locally too.
        latest = "2026-12-14T00:00:00Z"
        self.write(dict(ROW, effectiveStartDate=latest))
        rows = [dict(LIVE, effectiveStartDate=latest), LIVE, dict(LIVE, tierMinimumUnits=100)]
        self.opener.open.return_value = payload(rows)
        result = self.check(code=1)
        self.assertEqual(result["counts"], {"ambiguous": 1})
        self.assertIn("100", result["findings"][0]["detail"])
        rows[-1]["effectiveEndDate"] = latest
        self.opener.open.return_value = payload(rows[::-1])
        self.assertEqual(self.check()["counts"], {})

    def test_incomplete_lookup_is_an_error_not_missing_prices(self):
        for page in (
            payload([], "https://example.com/api/retail/prices"),
            payload([dict(LIVE, armRegionName="eastus")]),
            payload([dict(LIVE, type="Reservation")]),
            io.BytesIO(b'{"BillingCurrency": "USD"}'),
            io.BytesIO(b"broken"),
        ):
            with self.subTest(page=page):
                self.opener.open.return_value = page
                result = self.check(code=2)
                self.assertEqual(result["counts"], {})
                self.assertIn("error", result)
        self.opener.open.side_effect = TimeoutError("timed out")
        self.assertEqual(self.check(code=2)["requests"], 4)
        with patch.object(watch, "MAX_REQUESTS", 1):
            self.assertEqual(self.check(code=2)["requests"], 1)


if __name__ == "__main__":
    unittest.main()
