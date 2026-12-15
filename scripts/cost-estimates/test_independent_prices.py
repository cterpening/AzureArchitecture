"""Public arithmetic audit of the saved inventories, meter lines and scenario totals."""

import unittest
from dataclasses import replace
from decimal import ROUND_HALF_UP
from decimal import Decimal as D

import batch
import calculator_coverage as checks
import independent_prices as prices
import publish
import sizing

PERIODS = ("Day", "Month", "Year")


def display(value):
    places = D("0.000001") if 0 < value < D("0.005") else D("0.01")
    return format(value.quantize(places, rounding=ROUND_HALF_UP), "f")


def comparable_usd(amounts):
    """The calculator displays a product subtotal in cents, including sub-cent usage."""
    total = sum(amounts, D(0))
    return format(total.quantize(D("0.01"), rounding=ROUND_HALF_UP), "f")


def periods(amounts):
    if not amounts:
        return ("", "", "")
    month = sum(amounts)
    year = month * 12
    return tuple(display(n) for n in (year / 365, month, year))


def labels(row, line, path):
    if path == batch.PILOT:
        name = {
            "Standard Unit": "SignalR Standard S1",
            "B1": "App Service Linux B1",
            "Standard Message": "Example SignalR overage",
            "Analytics Logs Data Ingestion": "Example Analytics Logs",
        }[line.meter]
        return (name,), not name.startswith("Example")
    address = checks.resource(row).removeprefix(path + "/").replace("|", "\\|")
    capacity = row["Notes"].startswith("Capacity. ")
    basis = "Capacity" if capacity else "Example"
    amounts = [
        f"{qty:,.6f}".rstrip("0").rstrip(".") + f" × ${rate:f}" for qty, rate in line.reported_bands
    ]
    meter = line.meter
    if row["ServiceId"] in {"Starter_SqlGPLicense", "Starter_SqlMIGPLicense"}:
        meter = "SQL license " + meter
    description = f"{basis} · {meter} ({line.unit}) · {' + '.join(amounts)}"
    return (address, line.region, description), capacity


def details(path):
    """Read the published meter table, without depending on source link paths or row order."""
    page = (publish.ROOT / path / publish.DETAIL).read_text(encoding="utf-8")
    if path == batch.PILOT:
        section = page.split("## Cost breakdown", 1)[1].split("## ", 1)[0]
    else:
        section = page.split("## Priced items", 1)[1].split("## ", 1)[0]
    for line in section.splitlines():
        if not line.startswith("| ") or " | $" not in line:
            continue
        columns = line.strip("| ").split(" | ")
        if path == batch.PILOT:
            key = (columns[0],)
        else:
            key = (columns[0].split("`")[1], *columns[1:3])
        yield key, tuple(cell.removeprefix("$").replace(",", "") for cell in columns[-3:])


class IndependentPriceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog = prices.Catalog()
        cls.pilot = prices.Catalog(pilot=True)

    def assert_tier_pooling(self, rates, items):
        """Flag rows whose separate billing changes the cost under a shared schedule."""
        used = {}
        for service, line in items:
            # Blob and hierarchical storage share the Hot LRS meter label.
            rows = [
                r
                for r in rates.rates[line.region, line.meter, line.unit]
                if r["meterId"] == line.meter_id
            ]
            if not line.bands or len(rows) < 2:
                continue
            schedule = {r["tierMinimumUnits"]: r["unitPrice"] for r in rows}
            # Test free grants across regions. Keep paid volume bands within a meter.
            scope = (rows[0]["productId"], rows[0]["skuName"], line.meter, line.unit)
            if schedule[0]:
                scope += (line.region, rows[0]["meterId"])
            before = used.get(scope, D(0))
            used[scope] = before + sum(qty for qty, _ in line.bands)
            if before:
                low, high = (
                    replace(line, bands=prices.split_bands(qty, schedule)).monthly
                    for qty in (before, used[scope])
                )
                self.assertEqual(
                    line.monthly,
                    high - low,
                    f"Review billing scope for {service} {line.meter} in {line.region}. "
                    "Pooling changes the cost. Verify shared allowances and volume tiers.",
                )

    def test_pooling_detects_repeated_grants_and_volume_discounts(self):
        for service, fields in (
            (
                "Mgmt_LogAnalytics",
                {"Region": "eastus2", "SkuOrTier": "Pay-As-You-Go", "IngestedGB": 3},
            ),
            (
                "Networking_AzureDnsPrivateZones",
                {"BillingZone": "Zone 1", "PrivateZoneCount": 13, "MonthlyQueries": 0},
            ),
        ):
            row = {"ServiceId": service, "Currency": "USD", **fields}
            (line,) = self.catalog.charges(row)
            with (
                self.subTest(service=service),
                self.assertRaisesRegex(AssertionError, "Review billing scope"),
            ):
                self.assert_tier_pooling(self.catalog, [(service, line)] * 2)

    def test_inventory_charges_and_all_sizes(self):
        baseline = {r["Path"]: r for r in checks.read_csv(publish.CAT / "cost-estimates.csv")}
        for case in checks.read_csv(publish.CAT / "cost-scenarios.csv"):
            path = case["Path"]
            rates = self.pilot if path == batch.PILOT else self.catalog
            rows = checks.inventory(path)
            base = baseline.pop(path)
            self.assertEqual(len(rows), int(base["PricedRows"]), path)
            self.assertEqual("Partial" if rows else "Blocked", case["Status"], path)
            for size in sizing.FACTORS:
                with self.subTest(path=path, size=size):
                    amounts, capacity, invoice, items = [], [], [], []
                    for source in rows:
                        row = sizing.resized(source, size)
                        charges = rates.charges(row)
                        items.extend((row["ServiceId"], charge) for charge in charges)
                        amounts.append(sum((charge.monthly for charge in charges), D(0)))
                        if size == "M":
                            for charge in charges:
                                key, fixed = labels(row, charge, path)
                                invoice.append((key, periods([charge.monthly])))
                                if fixed:
                                    capacity.append(charge.monthly)
                    self.assert_tier_pooling(rates, items)
                    self.assertEqual(periods(amounts), tuple(case[f"{size}_{p}"] for p in PERIODS))
                    if size == "M":
                        self.assertEqual(
                            periods(amounts), tuple(base["PricedSubtotal" + p] for p in PERIODS)
                        )
                        self.assertEqual(
                            periods(capacity), tuple(base["Capacity" + p] for p in PERIODS)
                        )
                        if rows:
                            self.assertCountEqual(invoice, list(details(path)))
        self.assertFalse(baseline)

    def assert_observed_amounts(self, rates, rows, observation):
        monthly = sum(rates.monthly(row) for row in rows)
        self.assertEqual(comparable_usd([monthly]), observation["ComparableUSD"])
        if observation["ComparableAnnualUSD"]:
            self.assertEqual(comparable_usd([monthly * 12]), observation["ComparableAnnualUSD"])

    def test_every_recorded_calculator_comparison(self):
        observed = {}
        for sample in checks.read_csv(checks.CHECKS):
            path = sample["Path"]
            with self.subTest(
                path=path,
                size=sample["Size"],
                resource=sample["Resource"],
                service=sample["Service"],
            ):
                rows = checks.selected_rows(sample, checks.inventory(path))
                rates = self.pilot if path == batch.PILOT else self.catalog
                inputs = checks.signature(rows)
                self.assertNotIn(inputs, observed, "Use one observation per distinct input group")
                observed[inputs] = sample
                self.assert_observed_amounts(rates, rows, sample)

        # Identical inputs can draw rates from different snapshots, notably the SignalR pilot.
        for case, size, groups in checks.classified():
            path = case["Path"]
            rates = self.pilot if path == batch.PILOT else self.catalog
            for column, address, rows in groups:
                if column != "SameInputs":
                    continue
                with self.subTest(path=path, size=size, resource=address):
                    self.assert_observed_amounts(rates, rows, observed[checks.signature(rows)])

    def test_annual_checks_detect_hidden_rate_changes(self):
        row = {
            "ServiceId": "Starter_LakeHotLRS",
            "Quantity": "10",
            "Region": "eastus2",
            "Currency": "USD",
        }
        sample = {"ComparableUSD": "0.18", "ComparableAnnualUSD": "2.21"}
        self.assert_observed_amounts(self.catalog, [row], sample)
        with self.assertRaises(AssertionError):
            self.assert_observed_amounts(
                self.catalog, [row], dict(sample, ComparableAnnualUSD="2.16")
            )

    def test_observed_differences_are_explicit_and_current(self):
        differences = checks.differences()
        affected = set()
        for case, size, groups in checks.classified():
            path = case["Path"]
            rates = self.pilot if path == batch.PILOT else self.catalog
            for column, address, rows in groups:
                inputs = checks.signature(rows)
                self.assertEqual(column == "Different", inputs in differences)
                if column != "Different":
                    continue
                with self.subTest(path=path, size=size, resource=address):
                    affected.add(inputs)
                    comparison = differences[inputs]
                    retail = sum(rates.monthly(r) for r in rows)
                    observed = D(comparison["CalculatorUSD"])
                    self.assertTrue(observed.is_finite() and observed >= 0)
                    self.assertEqual(retail, D(comparison["RetailUSD"]))
                    # Compare each observed period independently. For example, 10 GB
                    # of Hot LRS storage rounds to the same monthly amount in both
                    # tools, even when their annual totals differ.
                    deltas = [observed - D(comparable_usd([retail]))]
                    if comparison["CalculatorAnnualUSD"]:
                        annual = D(comparison["CalculatorAnnualUSD"])
                        self.assertTrue(annual.is_finite() and annual >= 0)
                        deltas.append(annual - D(comparable_usd([retail * 12])))
                    self.assertTrue(any(deltas), "No difference remains. Recheck the quote.")
                    self.assertTrue(comparison["Notes"].strip())
                    self.assertTrue(comparison["Reference"].startswith("https://"))
        self.assertEqual(affected, set(differences))

    def test_calculator_rounds_once_to_cents(self):
        self.assertEqual(comparable_usd([D("0.165"), D("0.165")]), "0.33")
        self.assertEqual(comparable_usd([D("0.005")]), "0.01")
        self.assertEqual(comparable_usd([D("0.00015")]), "0.00")
        self.assertEqual(display(D("0.00015")), "0.000150")

    def test_jmeter_usage_does_not_add_the_optional_resource_fee(self):
        (row,) = (
            r
            for r in checks.inventory("devops/azure-load-testing")
            if r["ServiceId"] == "Starter_LoadTestVUH"
        )
        for size, hours in (("S", 25), ("M", 100), ("L", 400), ("XL", 1000)):
            priced = sizing.resized(row, size)
            self.assertEqual(D(priced["Quantity"]), hours)
            self.assertEqual(self.catalog.monthly(priced), hours * D("0.15"))
        self.assertEqual(self.catalog.monthly(dict(row, Quantity="10001")), D("1500.06"))

    def test_basic_event_grid_deliveries_and_queue_writes(self):
        source = checks.inventory("integration/azure-event-grid")
        self.assertCountEqual(
            [r["ServiceId"] for r in source],
            ["Starter_QueuePuts", "IoT_EventGrid", "Mgmt_LogAnalytics"],
        )
        for size, factor in sizing.FACTORS.items():
            with self.subTest(size=size):
                rows = {r["ServiceId"]: sizing.resized(r, size) for r in source}
                puts, grid = rows["Starter_QueuePuts"], rows["IoT_EventGrid"]
                events = 500_000 * factor
                self.assertEqual(D(puts["Quantity"]), events)
                self.assertEqual(D(grid["Operations100K"]) * 100_000, 2 * events)
                self.assertEqual(self.catalog.monthly(puts), events / 10_000 * D("0.004"))
                self.assertEqual(
                    self.catalog.monthly(grid), (2 * events - 100_000) / 100_000 * D("0.06")
                )

    def test_public_factory_runs_and_copy_hours_are_distinct(self):
        for path in (
            "data/azure-data-factory",
            "data/data-factory-etl",
            "data/etl-data-factory-synapse",
        ):
            source = [
                r
                for r in checks.inventory(path)
                if r["ServiceId"] in {"Starter_AzureActivities", "Starter_AzureCopy"}
            ]
            for size, factor in sizing.FACTORS.items():
                with self.subTest(path=path, size=size):
                    rows = {r["ServiceId"]: sizing.resized(r, size) for r in source}
                    # A feasible example is 100 six-minute copies at 4 DIUs and
                    # 900 other orchestration events, scaled in the same ratio.
                    runs = (100 + 900) * factor
                    diu_hours = 100 * factor * 6 * 4 / 60
                    self.assertEqual(D(rows["Starter_AzureActivities"]["Quantity"]), runs)
                    self.assertEqual(D(rows["Starter_AzureCopy"]["Quantity"]), diu_hours)
                    self.assertEqual(
                        sum(self.catalog.monthly(r) for r in rows.values()),
                        runs / 1000 + diu_hours * D("0.25"),
                    )

    def test_redis_p1_calculator_totals_scale_per_node_in_each_shard(self):
        row = next(
            r
            for r in checks.inventory("database/managed-redis")
            if r["ServiceId"] == "Starter_RedisP1"
        )
        self.assertEqual(D(row["Quantity"]), 1460)
        for shards, extra, monthly, annual in (
            (1, 0, "404.42", "4853.04"),
            (1, 1, "606.63", "7279.56"),
            (1, 2, "808.84", "9706.08"),
            (2, 2, "1617.68", "19412.16"),
        ):
            with self.subTest(shards=shards, extra=extra):
                usage = dict(row, Quantity=str(shards * (2 + extra) * 730))
                (charge,) = self.catalog.charges(usage)
                self.assertEqual(charge.meter, "P1 Cache Instance")
                self.assertEqual(charge.monthly, D(monthly))
                self.assertEqual(12 * charge.monthly, D(annual))

    def test_iot_hub_and_provisioning_share_one_product_total(self):
        # The calculator quotes the hub and DPS together. The comparison for
        # DPS excludes the hub, which the inventory bills on its own line.
        for path in ("industry/iot-hub-architecture", "industry/iot-hub-dps"):
            rows = [r for r in checks.inventory(path) if r["ServiceId"].startswith("IoT_IoTHub")]
            self.assertEqual(len(rows), 2)
            quotes = {
                s["Size"]: s
                for s in checks.read_csv(checks.CHECKS)
                if s["Service"] == "IoT_IoTHubDeviceProvisioningService" and s["Path"] == path
            }
            for size, annual in {"S": 303, "M": 312, "L": 348, "XL": 420}.items():
                with self.subTest(path=path, size=size):
                    amounts = {
                        r["ServiceId"]: self.catalog.monthly(sizing.resized(r, size)) for r in rows
                    }
                    total = sum(amounts.values())
                    self.assertEqual(amounts["IoT_IoTHub"], D(quotes[size]["ExcludedUSD"]))
                    self.assertEqual(total, D(quotes[size]["CalculatorProductUSD"]))
                    self.assertEqual(total * 12, annual)

    def test_sql_license_and_standby_alternatives_keep_storage(self):
        """Only the license changes, even when storage or log usage has fractional costs."""
        alternatives = {
            "database/sql-ledger": (
                "Starter_SqlGPLicense",
                1460,
                ["373.09", "387.24", "471.44", "639.85"],
            ),
            "database/azure-sql-managed-instance-auto": (
                "Starter_SqlMIGPLicense",
                2920,
                ["736.38", "750.18", "832.98", "998.58"],
            ),
            "disaster-recovery/sql-auto-failover": (
                "Starter_SqlGPLicense",
                -1460,
                ["599.99", "613.79", "696.59", "862.19"],
            ),
        }
        review = {
            r["Path"]: r for r in checks.read_csv(checks.CHECKS.with_name("scope-checks.csv"))
        }
        for path, (license_id, hours, expected) in alternatives.items():
            inputs = {
                "ServiceId": license_id,
                "Quantity": str(abs(hours)),
                "Region": "eastus2",
                "Currency": "USD",
            }
            adjustment = self.catalog.monthly(inputs) * (1 if hours > 0 else -1)
            rows = checks.inventory(path)
            self.assertEqual(review[path]["AlternativeMUSD"], expected[1])
            for size, replacement in zip(("S", "M", "L", "XL"), expected, strict=True):
                with self.subTest(path=path, size=size):
                    subtotal = sum(self.catalog.monthly(sizing.resized(r, size)) for r in rows)
                    self.assertEqual(comparable_usd([subtotal, adjustment]), replacement)

    def test_regional_sql_quotes_with_default_storage(self):
        rows = checks.inventory("disaster-recovery/sql-auto-failover")
        for region in ("eastus2", "westus2"):
            database = [
                r
                for r in rows
                if r["Region"] == region
                and r["ServiceId"]
                in {"DB_SqlDatabase", "Starter_SqlGPLicense", "Starter_SqlGPStorage"}
            ]
            charges = [self.catalog.monthly(r) for r in database]
            self.assertCountEqual(charges, [D("222.23682"), D("145.95036"), D("4.784")])
            # Calculator total for 32 GB plus 9.6 GB logs, with no excess backups.
            self.assertEqual(comparable_usd(charges), "372.97")
            self.assertEqual(comparable_usd([sum(charges) * 12]), "4475.65")

    def test_free_band_and_fractional_prices(self):
        rates = {D(5): D("2.76"), D(0): D(0), D(9): D("0.00015")}
        self.assertEqual(prices.split_bands(D(5), rates), ((5, 0),))
        bands = prices.split_bands(D("10.5"), rates)
        self.assertEqual(bands, ((5, 0), (4, D("2.76")), (D("1.5"), D("0.00015"))))
        self.assertEqual(periods([D("0.165"), D("0.165")])[1], "0.33")
        with self.assertRaises(ValueError):
            prices.split_bands(D(2), {D(1): D(1)})

    def test_allowances_keep_a_priced_zero_distinct_from_missing_evidence(self):
        sync = {
            "ServiceId": "Storage_AzureFileSync",
            "Currency": "USD",
            "Region": "eastus2",
            "StorageSyncServiceCount": "1",
            "RegisteredServerCount": "1",
        }
        self.assertEqual(periods([self.catalog.monthly(sync)]), ("0.00", "0.00", "0.00"))
        self.assertEqual(periods([]), ("", "", ""))
        self.assertEqual(self.catalog.monthly(dict(sync, RegisteredServerCount="2")), D(5))

    def test_vm_sku_is_insufficient_without_os(self):
        vm = {
            "ServiceId": "Compute_VM",
            "Currency": "USD",
            "Region": "eastus2",
            "SkuOrTier": "Standard_D8s_v5",
            "InstanceCount": "2",
            "HoursPerMonth": "730",
        }
        for os_name, hourly in (("Linux", "0.384"), ("Windows", "0.752")):
            monthly = self.catalog.monthly(dict(vm, OperatingSystem=os_name))
            self.assertEqual(monthly, 1460 * D(hourly))
        with self.assertRaisesRegex(ValueError, "Missing or ambiguous VM"):
            self.catalog.monthly(dict(vm, OperatingSystem="Unknown"))

    def test_wrong_units_missing_rates_and_unknown_inputs_fail(self):
        row = {
            "ServiceId": "Mgmt_LogAnalytics",
            "SkuOrTier": "Pay-As-You-Go",
            "Currency": "USD",
            "Region": "eastus2",
            "IngestedGB": "10",
        }
        rates = prices.Catalog()
        self.assertEqual(rates.monthly(row), D("13.80"))
        for changes in (
            {"SkuOrTier": "Other"},
            {"Region": "unknown"},
            {"IngestedGB": "-1"},
            {"BillingZone": "Zone 1"},
            {"ExtraUnits": "10"},
        ):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                rates.monthly(dict(row, **changes))
        key = ("eastus2", "Analytics Logs Data Ingestion", "1 GB")
        rates.rates[key].append(dict(rates.rates[key][0], skuId="other"))
        with self.assertRaisesRegex(ValueError, "Missing or ambiguous"):
            rates.monthly(row)
        rates.rates[key].pop()
        rates.rates[(*key[:2], "1 TB")] = rates.rates.pop(key)
        with self.assertRaisesRegex(ValueError, "Missing or ambiguous"):
            rates.monthly(row)


if __name__ == "__main__":
    unittest.main()
