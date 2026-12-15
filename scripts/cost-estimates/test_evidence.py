"""Keep the pricing review traceable to its sources and the published comparison."""

import csv
import unittest
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path

HERE = Path(__file__).resolve().parent
CATALOG = HERE.parents[1] / "catalog"


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream, strict=True))


def rate(meter, region, unit, tier="0"):
    rows = read(CATALOG / "cost-rates.csv") + read(HERE / "optional-rates.csv")
    (record,) = [
        r
        for r in rows
        if r["meterId"] == meter
        and r["armRegionName"] == region
        and Decimal(r["tierMinimumUnits"]) == Decimal(tier)
    ]
    if (record["currencyCode"], record["type"], record["unitOfMeasure"]) != (
        "USD",
        "Consumption",
        unit,
    ):
        raise ValueError(f"Unexpected unit or price basis for {meter}")
    return Decimal(record["unitPrice"])


class EvidenceTests(unittest.TestCase):
    def test_optional_storage_and_ml_runtime_are_separate_from_baseline(self):
        examples = {r["Path"]: r for r in read(CATALOG / "cost-estimates.csv")}
        for suffix, meter, low, high in (
            ("server", "cab2a5d6-bf7c-5327-a56f-f8d27e55a518", "28.51", "29.89"),
            ("ha", "06ce5ff6-dd33-5a36-b8e4-5f3b9453f867", "268.06", "270.82"),
        ):
            case = examples["database/mysql-flexible-" + suffix]
            storage = rate(meter, "eastus2", "1 GB/Month")
            base = Decimal(case["PricedSubtotalMonth"])
            self.assertEqual(base + 20 * storage, Decimal(low))
            self.assertEqual(base + 32 * storage, Decimal(high))

        instance = rate("51b394a1-a487-4d04-883b-a38c04b1d9eb", "eastus2", "1 Hour")
        disk = rate("37f4764d-a5d4-4e3f-adc4-5da17d28498d", "eastus2", "1/Month")
        self.assertEqual(160 * instance + disk, Decimal("54.56"))
        self.assertEqual(730 * instance + disk, Decimal("185.09"))

    def test_plan_covers_every_blocked_and_limited_case(self):
        plan = read(HERE / "evidence-plan.csv")
        paths = [row["Path"] for row in plan]
        self.assertEqual(len(paths), len(set(paths)))
        review = {r["Path"] for r in read(CATALOG / "cost-input-review.csv")}
        self.assertFalse(set(paths) - review)
        for row in read(CATALOG / "cost-estimates.csv"):
            if row["Scope"] in {"No priced rows", "Logs or secrets only", "Log ingestion only"}:
                self.assertIn(row["Path"], paths)
        for row in plan:
            self.assertIn(
                row["PrimarySource"],
                {"Inventory", "Configuration", "Entitlement", "Telemetry", "Quote"},
            )
            for key in ("Measure", "Unit", "Evidence"):
                self.assertTrue(row[key].strip(), row["Path"])
            if row["PilotWhen"]:
                self.assertTrue(row["PilotWhen"].startswith("If "), row["Path"])

    def test_alternatives_use_their_own_region_and_allowance(self):
        checks = {r["Path"]: r for r in read(HERE / "scope-checks.csv")}

        def compare(case, total):
            amount = total.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
            self.assertEqual(str(amount), checks[case]["AlternativeMUSD"], case)

        resource = rate("0dae6d10-8474-58f8-8439-26f7a005d8dd", "eastus2", "1")
        for load in ("devops/azure-load-testing", "devops/azure-load-testing-new"):
            compare(load, Decimal(checks[load]["PublishedMUSD"]) + resource)
        pipeline = "devops/cicd-pipeline-azure-devops"
        probe = rate("9171690a-7332-5fba-abef-fd374d09e1f7", "eastus", "1")
        compare(pipeline, Decimal(checks[pipeline]["PublishedMUSD"]) + 2 * 730 * 12 * probe)

        # M logs assume the first 5 GB are still free. Moving regions changes the rate.
        logs = 5 * rate("ec00a25a-ab14-4b7b-a94f-66581f123295", "eastus2", "1 GB", "5")
        east_logs = 5 * rate("ffbd06c0-e72e-42b6-b612-f03144b476df", "eastus", "1 GB", "5")
        hsm = rate("56de2872-64e9-5a11-82f1-b1c0d1564a12", "eastus", "1 Hour")
        compare("security/azure-payment-hsm", 730 * hsm + east_logs)
        ru = rate("65d4ded2-41ae-43a8-bb68-3c200e1ba864", "eastus2", "1/Hour")
        compare("database/cosmos-mongodb", 4 * 730 * ru + logs)
        coordinator = rate("b9d602ca-e58b-4450-bf52-b964aee6ff1b", "eastus2", "1 Hour")
        worker = rate("7139e41f-3529-458c-ae9e-bbb6b4361b26", "eastus2", "1 Hour")
        disk = rate("63f83a85-4da3-4cdd-a98e-191444d06d37", "eastus2", "1 GiB/Month")
        compare(
            "database/cosmos-db-postgresql",
            4 * 730 * (coordinator + 2 * worker) + (128 + 2 * 512) * disk + logs,
        )

        for suffix, cores, meter in (
            ("", 2, "dcc4f53b-1e63-56a6-9d92-e6d0672ded25"),
            ("-v2", 6, "e34d42e2-642e-512c-a2a0-1e4d94f60b67"),
        ):
            case = "compute/azure-spring-apps" + suffix
            base = Decimal(checks[case]["PreviousMUSD"])
            price = rate(meter, "eastus2", "1 Hour")
            self.assertEqual(base + 730 * price, Decimal(checks[case]["PublishedMUSD"]))
            compare(case, base + (730 - Decimal(50) / cores) * price)
