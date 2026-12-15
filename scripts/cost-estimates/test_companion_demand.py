"""Guard companion quantities against public sources without running the deployments."""

import ast
import json
import unittest
from collections import Counter
from decimal import Decimal

import companion_demand as demand
import hcl2


def resource(path, source, kind):
    doc = hcl2.loads((demand.ROOT / path / source).read_text(encoding="utf-8"))
    (result,) = [r for block in doc["resource"] for r in block.get(kind, {}).values()]
    return result


def fixture(path, source):
    return json.loads((demand.ROOT / path / source).read_text(encoding="utf-8"))


class CompanionDemandTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = demand.scenarios()

    def quantities(self, path):
        return [Decimal(r["quantity"]) for r in self.rows if r["path"] == path]

    def test_reproducible_sources_and_unique_scenarios(self):
        self.assertEqual(self.rows, demand.scenarios())
        counts = Counter(r["path"] for r in self.rows)
        self.assertEqual(len(counts), 7)
        self.assertGreaterEqual(min(counts.values()), 2)
        keys = {(r["path"], r["driver"], r["scenario"]) for r in self.rows}
        self.assertEqual(len(keys), len(self.rows))
        for row in self.rows:
            self.assertEqual(
                set(row),
                {
                    "path",
                    "driver",
                    "scenario",
                    "quantity",
                    "unit",
                    "assumptions",
                    "source",
                    "exclusions",
                },
            )
            self.assertTrue(all(str(v).strip() for v in row.values()))
            source = demand.ROOT / row["source"]
            self.assertTrue(source.is_file() and source.is_relative_to(demand.ROOT / row["path"]))

    def test_pooled_desktops_cross_the_host_limit(self):
        pool = resource(demand.DESKTOP, "main.tf", "azurerm_virtual_desktop_host_pool")
        self.assertEqual((pool["type"], pool["load_balancer_type"]), ("Pooled", "BreadthFirst"))
        self.assertEqual(pool["maximum_sessions_allowed"], demand.MAX_SESSIONS)
        self.assertEqual(self.quantities(demand.DESKTOP), [1, 2, 3])

    def test_three_distinct_sap_vms_without_ha(self):
        profile = fixture(demand.SAP, "profile.example.json")
        self.assertIs(profile["ha"], False)
        self.assertCountEqual([h["role"] for h in profile["hosts"]], ["hana", "ascs", "pas"])
        self.assertEqual(len({h["vm"].lower() for h in profile["hosts"]}), 3)
        self.assertEqual(self.quantities(demand.SAP), [12, 72])

    def test_ims_counts_calls_including_two_expected_misses(self):
        self.assertEqual(Counter(status for _, status, _ in demand._trace()), {"OK": 15, "GE": 2})
        self.assertEqual(self.quantities(demand.IMS), [17, 1700])

    def test_budget_alert_boundaries_in_billing_currency(self):
        budget = resource(
            demand.VENDING, "terraform/main.tf", "azurerm_consumption_budget_subscription"
        )
        self.assertEqual(
            (budget["amount"], budget["time_grain"]), ("${var.request.budgetAmount}", "Monthly")
        )
        (alert,) = budget["notification"]
        self.assertIs(alert["enabled"], True)
        self.assertEqual(
            (alert["operator"], alert["threshold_type"], alert["threshold"]),
            ("GreaterThan", "Actual", demand.ALERT_PERCENT),
        )
        amounts = {}
        for row in self.rows:
            if row["path"] == demand.VENDING:
                self.assertEqual(row["unit"], "billing currency units")
                record = json.loads((demand.ROOT / row["source"]).read_text(encoding="utf-8"))
                self.assertEqual(
                    (record["status"], record["requestId"]), ("approved", row["scenario"])
                )
                amounts[row["scenario"]] = record["budgetAmount"], row["quantity"]
        self.assertEqual(amounts, {"app-test": (500, 400), "app-prod": (1500, 1200)})

    def test_two_full_image_reads_exclude_manifest_reads(self):
        path = demand.ROOT / demand.POWER / "transfer.py"
        tree = ast.parse(path.read_text(encoding="utf-8"))
        methods = {fn.name: fn for fn in tree.body if isinstance(fn, ast.FunctionDef)}
        for name in ("stage", "retrieve"):
            (read,) = [
                node
                for node in ast.walk(methods[name])
                if isinstance(node, ast.Call) and ast.unparse(node.func) == "image.download_blob"
            ]
            self.assertFalse(read.args)
            self.assertEqual({kw.arg for kw in read.keywords}, {"etag", "match_condition"})
            self.assertIn(ast.unparse(read) + ".chunks()", ast.unparse(methods[name]))
        self.assertEqual(self.quantities(demand.POWER), [21_474_836_480, 214_748_364_800])

    def test_exchange_group_exclusion_precedes_each_entitlement_check(self):
        policy = resource(demand.EXCHANGE, "terraform/main.tf", "azuread_conditional_access_policy")
        self.assertEqual(policy["for_each"], "${local.profiles}")
        (users,) = policy["conditions"][0]["users"]
        self.assertEqual(users["included_groups"], ["${var.pilot_group_id}"])
        self.assertEqual(users["excluded_groups"], ["${var.emergency_group_id}"])
        self.assertEqual(len(fixture(demand.EXCHANGE, "terraform/profiles.json")), 4)
        self.assertEqual(demand.shortfalls([1, 1, 2, 3], [3, 4], [1, 3, 4], [2, 1]), (2, 1, 0))
        self.assertEqual(self.quantities(demand.EXCHANGE), [2, 1, 3, 5])

    def test_benchmark_counts_owner_on_both_resource_types(self):
        controls = fixture(demand.BENCHMARK, "controls.json")
        kinds = Counter(t for c in controls for t in c["resourceTypes"])
        self.assertEqual(
            kinds, {"Microsoft.Compute/virtualMachines": 4, "Microsoft.Storage/storageAccounts": 4}
        )
        self.assertEqual(len({c["key"] for c in controls}), 7)
        self.assertEqual([c["key"] for c in controls if len(c["resourceTypes"]) == 2], ["owner"])
        self.assertEqual(self.quantities(demand.BENCHMARK), [8, 80])
