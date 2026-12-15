"""Check workflow demand against the source files without running any service client."""

import ast
import hashlib
import json
import unittest
from decimal import Decimal
from pathlib import Path

import hcl2
import workflow_demand as demand

ROOT = Path(__file__).resolve().parents[2]
CDC = "data/event-hubs-kafka/mainframe-cdc"
TIC = "security/zero-trust-network-firewall/tic-export"
MQ = "integration/logic-apps-standard/ibm-mq"
ARC = "hybrid/arc-enabled-kubernetes/adaptive-apps"
NSG = "networking/network-security-module"
XDR = "security/microsoft-defender-for-cloud/xdr"


def read(path):
    raw = (ROOT / path).read_text(encoding="utf-8-sig")
    return hcl2.loads(raw) if path.endswith(".tf") else json.loads(raw)


def block(doc, kind, name):
    (attrs,) = [r[kind][name] for r in doc["resource"] if name in r.get(kind, {})]
    return attrs


class WorkflowDemandTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = demand.scenarios()

    def amounts(self, path, unit):
        return {
            r["scenario"]: Decimal(r["quantity"])
            for r in self.rows
            if (r["path"], r["unit"]) == (path, unit)
        }

    def test_seven_deployments_with_traceable_unique_scenarios(self):
        self.assertEqual(
            {r["path"] for r in self.rows},
            {CDC, TIC, MQ, NSG, XDR, ARC + "/recipes/edge", ARC + "/recipes/connected"},
        )
        identifiers = {(r["path"], r["driver"], r["scenario"]) for r in self.rows}
        self.assertEqual(len(identifiers), len(self.rows))
        self.assertEqual(len(self.rows), 18)
        for row in self.rows:
            self.assertTrue((ROOT / row["source"]).is_file())
            self.assertTrue(row["assumptions"] and row["exclusions"])

    def test_payloads_use_the_aggregate_event_rate_and_one_retention_window(self):
        cdc = read(CDC + "/terraform/hub.tf")
        tic = read(TIC + "/terraform/main.tf")
        changes = block(cdc, "azurerm_eventhub", "changes")
        pilot = block(tic, "azurerm_eventhub", "pilot")
        self.assertEqual(changes["partition_count"], 1)
        self.assertEqual(
            changes["retention_description"],
            [{"cleanup_policy": "Delete", "retention_time_in_hours": 168}],
        )
        self.assertEqual((pilot["partition_count"], pilot["message_retention"]), (2, 2))
        export = block(tic, "azurerm_monitor_diagnostic_setting", "export")
        self.assertEqual(export["enabled_log"], [{"category": "AzureFirewallNetworkRule"}])
        for path, days in ((CDC, 7), (TIC, 2)):
            for unit, window in (("GiB/30 days", 30), ("GiB", days)):
                byte_count = {k: v * 2**30 for k, v in self.amounts(path, unit).items()}
                one_per_second = 86_400 * window * 1024
                self.assertEqual(
                    byte_count, {"1 event/s": one_per_second, "100 events/s": 100 * one_per_second}
                )

    def test_mq_success_path_has_five_calls_and_one_sequential_poll(self):
        definition = read(MQ + "/workflow/mq-inbox/workflow.json")["definition"]
        trigger = definition["triggers"]["Poll"]
        self.assertEqual(trigger["recurrence"], {"frequency": "Second", "interval": 1})
        self.assertEqual(trigger["runtimeConfiguration"]["concurrency"], {"runs": 1})
        root = definition["actions"]
        message = root["Has_message"]
        self.assertEqual(message["expression"]["equals"][-1], 200)
        self.assertEqual(message["else"]["actions"]["Idle"]["type"], "Compose")
        write = message["actions"]["Has_id"]["actions"]
        readback = write["Stored_or_exists"]["actions"]
        notify = readback["Same_receipt"]["actions"]
        calls = [
            root["Browse"],
            write["Store"],
            readback["Readback"],
            notify["Notify"],
            notify["Acknowledge"],
        ]
        self.assertEqual(
            [a["inputs"]["method"] for a in calls], ["GET", "PUT", "GET", "POST", "DELETE"]
        )
        self.assertEqual(notify["Acknowledge"]["runAfter"], {"Notify": ["Succeeded"]})
        self.assertEqual(
            self.amounts(MQ, "calls/month"), {"1000 messages": 5_000, "100000 messages": 500_000}
        )

    def test_journal_recipes_share_serialization_without_provisioning_capacity(self):
        for site, host in (
            ("edge", "site-journal.${var.context.runtime.kubernetes.namespace}.svc.cluster.local"),
            ("connected", "${var.host}"),
        ):
            (output,) = read(f"{ARC}/recipes/{site}/main.tf")["output"]
            result = output["result"]["value"]
            self.assertEqual((result["resources"], result["values"]["host"]), ([], host))
        tree = ast.parse((ROOT / ARC / "dispatch.py").read_text(encoding="utf-8"))
        (event,) = [
            node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == "event"
        ]
        (serialize,) = [
            c
            for c in ast.walk(event)
            if isinstance(c, ast.Call) and ast.unparse(c.func) == "json.dumps"
        ]
        options = {k.arg: ast.literal_eval(k.value) for k in serialize.keywords}
        self.assertEqual(options, {"sort_keys": True, "separators": (",", ":")})
        self.assertIn("hashlib.sha256(raw.encode()).hexdigest()", ast.unparse(event))
        (write,) = [
            ast.literal_eval(n.value.args[0])
            for n in tree.body
            if isinstance(n, ast.Assign) and ast.unparse(n.targets[0]) == "WRITE"
        ]
        self.assertIn("redis.call('SET',KEYS[1],ARGV[1])", write)
        self.assertIn(
            "if ARGV[5] == 'local' then redis.call('HSET',KEYS[3],ARGV[3],ARGV[6])", write
        )
        data = {
            "order": "ORDER-0001",
            "status": "scheduled",
            "previous": "00000000-0000-4000-8000-000000000000",
            "event": "00000000-0000-4000-8000-000000000001",
        }
        raw = json.dumps(data, **options).encode()
        digest = hashlib.sha256(raw).hexdigest().encode("ascii")
        for site, payload in (("edge", raw), ("connected", digest)):
            self.assertEqual(
                self.amounts(f"{ARC}/recipes/{site}", "bytes"),
                {"1 h": len(payload) * 1_000, "24 h": len(payload) * 24_000},
            )

    def test_optional_diagnostics_have_two_categories_on_four_groups(self):
        module = read(NSG + "/terraform/main.tf")
        tiers = read(NSG + "/terraform/rules.tf")["locals"][0]["rules"]
        self.assertEqual(set(tiers), {"web", "app", "data", "management"})
        self.assertEqual(
            block(module, "azurerm_network_security_group", "tier")["for_each"], "${local.rules}"
        )
        setting = block(module, "azurerm_monitor_diagnostic_setting", "nsg")
        self.assertEqual(
            setting["for_each"],
            "${var.log_analytics_workspace_id == null ? toset([]) : toset(keys(local.rules))}",
        )
        self.assertCountEqual(
            [log["category"] for log in setting["enabled_log"]],
            ["NetworkSecurityGroupEvent", "NetworkSecurityGroupRuleCounter"],
        )
        self.assertEqual(
            self.amounts(NSG, "category and NSG pairs"),
            {"No workspace": 0, "Workspace supplied": 8},
        )

    def test_product_aliases_do_not_multiply_coverage(self):
        products = read(XDR + "/products.json")
        self.assertEqual(
            set(products),
            {
                "microsoftDefenderFor" + p
                for p in ("Endpoint", "Office365", "Cloud", "Identity", "CloudApps")
            },
        )
        self.assertEqual(sum(map(len, products.values())), 11)
        self.assertEqual(self.amounts(XDR, "product families"), {"1 source": 1, "5 sources": 5})
