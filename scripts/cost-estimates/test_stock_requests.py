"""Guard the two-app stock pilot assumptions, quantities and exact Consumption charges."""

import io
import json
import unittest
from contextlib import redirect_stderr, redirect_stdout
from decimal import Decimal
from unittest.mock import patch

import inventory
import stock_requests as stock

CASE = "ai-ml/azure-ai-foundry-agent-baseline/stock-requests"
T = 2_628_000


class StockRequestsTests(unittest.TestCase):
    def test_two_internal_apps_on_an_existing_test_environment(self):
        folder = CASE + "/terraform"
        data = inventory.parse(folder)
        rows, gaps, regions, used = inventory.extract(CASE, folder, data)
        self.assertEqual(
            (gaps, regions, used), ([], ["eastus2"], ["tests/stock.tftest.hcl#location"])
        )
        app = next(
            r["azurerm_container_app"]["service"]
            for r in data["main.tf"]["resource"]
            if "azurerm_container_app" in r
        )
        self.assertEqual(
            app["container_app_environment_id"],
            "${data.azurerm_container_app_environment.pilot.id}",
        )
        apps = [r for r in rows if r["type"] == "azurerm_container_app"]
        self.assertCountEqual(
            [r["address"] for r in apps],
            [
                'azurerm_container_app.service["workflow"]',
                'azurerm_container_app.service["stockroom"]',
            ],
        )
        for row in apps:
            attrs = row["attrs"]
            self.assertEqual(
                (row["region"], row["count"], attrs["revision_mode"]), ("eastus2", 1, "Single")
            )
            self.assertNotIn("workload_profile_name", attrs)
            (ingress,) = attrs["ingress"]
            self.assertIs(ingress["external_enabled"], False)
            (template,) = attrs["template"]
            self.assertEqual(set(template), {"min_replicas", "max_replicas", "container"})
            self.assertEqual(
                (template["min_replicas"], template["max_replicas"]), (1, stock.MAX_REPLICAS)
            )
            (container,) = template["container"]
            self.assertEqual((container["cpu"], container["memory"]), (0.5, "1Gi"))

    def test_examples_use_one_subscription_allowance(self):
        for name, exhausted, full in (
            ("minimum-idle", "23.652", "22.032"),
            ("minimum-active", "78.84", "73.44"),
            ("maximum-active", "236.52", "231.12"),
        ):
            for grants, expected in (("exhausted", exhausted), ("full", full)):
                with (
                    self.subTest(name=name, grants=grants),
                    redirect_stdout(io.StringIO()) as stdout,
                ):
                    stock.main(["--example", name, "--grants", grants])
                    result = json.loads(stdout.getvalue())
                    self.assertEqual(result["illustrativeScenario"], name)
                    self.assertEqual(Decimal(result["monthlyUSD"]), Decimal(expected))
                    self.assertEqual(len(result["meters"]), 2)
                    included = sorted(int(r["included"]) for r in result["meters"].values())
                    self.assertEqual(included, [180_000, 360_000] if grants == "full" else [0, 0])

    def test_measured_pairs_keep_app_state_and_four_distinct_meters(self):
        with redirect_stdout(io.StringIO()) as stdout:
            stock.main(
                [
                    "--workflow",
                    "1314000",
                    "1314000",
                    "--stockroom",
                    "2628000",
                    "0",
                    "--grants",
                    "exhausted",
                ]
            )
        result = json.loads(stdout.getvalue())
        self.assertNotIn("illustrativeScenario", result)
        self.assertEqual(result["replicaSeconds"]["workflow"], {"active": T // 2, "idle": T // 2})
        self.assertEqual(result["replicaSeconds"]["stockroom"], {"active": T, "idle": 0})
        meters = result["meters"]
        self.assertEqual(len({r["meterId"] for r in meters.values()}), 4)
        for name, quantity, price in (
            ("vCPU Active", 1_971_000, "0.000024"),
            ("Memory Active", 3_942_000, "0.000003"),
            ("vCPU Idle", 657_000, "0.000003"),
            ("Memory Idle", 1_314_000, "0.000003"),
        ):
            row = meters[f"Standard {name} Usage"]
            self.assertEqual(Decimal(row["quantity"]), quantity)
            self.assertEqual(Decimal(row["unitUSD"]), Decimal(price))
            self.assertEqual(Decimal(row["monthlyUSD"]), quantity * Decimal(price))
        self.assertEqual(Decimal(result["monthlyUSD"]), Decimal("65.043"))

    def test_scale_out_is_active_even_for_the_first_replica(self):
        total = stock.estimate((3, T - 1), (0, T), grants="exhausted")
        self.assertEqual(Decimal(total["monthlyUSD"]), Decimal("23.6520405"))
        for invalid in (
            (4, T - 1),
            (0, T - 1),
            (0, T + 1),
            (3 * T + 1, 0),
            (-1, T),
            (True, T - 1),
            (1.0, T - 1),
            (T,),
            None,
        ):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                stock.estimate((T, 0), invalid, grants="exhausted")

    def test_rejects_ambiguous_inputs_and_missing_idle_schedule(self):
        for args in (
            "--example minimum-active",
            "--example minimum-active --grants full --grants exhausted",
            "--example minimum-active --grants full --workflow 2628000 0",
            "--grants exhausted --workflow 2628000 0",
            "--grants full --workflow 0 2628000 --stockroom 2628000 0",
            "--grants full --workflow 1 2627999 --stockroom 2628000 0",
        ):
            with (
                self.subTest(args=args),
                redirect_stderr(io.StringIO()),
                self.assertRaises(SystemExit) as error,
            ):
                stock.main(args.split())
            self.assertEqual(error.exception.code, 2)
        with patch.object(stock, "IDLE", stock.ACTIVE), self.assertRaisesRegex(ValueError, "Idle"):
            stock.estimate((T, 0), (0, T), grants="exhausted")
