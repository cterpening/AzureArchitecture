"""Cross-check the pilot sources and independently price the medium retail lines."""

import json
import unittest
from decimal import ROUND_HALF_UP
from decimal import Decimal as D

import hcl2
from inventory import ROOT, parse
from quote_profiles import PROFILES
from workload_quote import RateBook, estimate, template


def block(alias, parent=False):
    path = ROOT / PROFILES[alias].path
    if parent:
        path = path.parent
    docs = parse(path / "terraform" if (path / "terraform").is_dir() else path)
    values = {
        f"{kind}.{name}": attrs
        for doc in docs.values()
        for obj in doc.get("resource", [])
        for kind, entries in obj.items()
        for name, attrs in entries.items()
    }
    values["defaults"] = {
        name: spec.get("default")
        for doc in docs.values()
        for obj in doc.get("variable", [])
        for name, spec in obj.items()
    }
    return values


def fixture(alias, name):
    path = ROOT / PROFILES[alias].path / f"terraform/tests/{name}.tftest.hcl"
    return hcl2.loads(path.read_text(encoding="utf-8"))


class QuoteSources(unittest.TestCase):
    def test_event_hubs(self):
        parent = block("cdc", parent=True)
        ns = parent["azurerm_eventhub_namespace.main"]
        self.assertEqual(ns["sku"], "Standard")
        self.assertEqual(ns["capacity"], "${var.throughput_units}")
        self.assertEqual(parent["defaults"]["throughput_units"], 1)
        self.assertFalse(parent["defaults"]["auto_inflate_enabled"])
        self.assertEqual(parent["defaults"]["location"], PROFILES["cdc"].region)
        self.assertTrue(parent["azurerm_eventhub.telemetry"]["capture_description"][0]["enabled"])
        # Capture is a namespace charge driven by the parent, not by each pilot hub.
        for alias, hub in (("cdc", "changes"), ("tic-export", "pilot")):
            config = block(alias)[f"azurerm_eventhub.{hub}"]
            self.assertEqual(config["namespace_id"], "${var.namespace_id}")
            self.assertNotIn("capture_description", config)
        self.assertEqual(block("tic-export", True)["defaults"]["firewall_sku_tier"], "Premium")
        export = fixture("tic-export", "export")["variables"][0]
        self.assertEqual(export["location"], PROFILES["tic-export"].region)

    def test_workflow_and_migration_storage(self):
        parent = block("ibm-mq", parent=True)
        self.assertEqual(parent["defaults"]["location"], PROFILES["ibm-mq"].region)
        self.assertEqual(parent["azurerm_service_plan.main"]["sku_name"], "WS1")
        storage = parent["azurerm_storage_account.main"]
        self.assertEqual(
            (storage["account_tier"], storage["account_replication_type"]), ("Standard", "LRS")
        )
        pilot = block("ibm-mq")
        for resource in ("azurerm_storage_container.receipts", "azurerm_storage_queue.ready"):
            self.assertEqual(
                pilot[resource]["storage_account_id"], "${data.azurerm_storage_account.account.id}"
            )
        transfer = block("skytap")["azurerm_storage_container.pilot"]
        self.assertEqual(transfer["storage_account_id"], "${var.storage_account_id}")

    def test_sql_hosts(self):
        pilot = block("ims")["azurerm_mssql_managed_database.pilot"]
        self.assertEqual(pilot["managed_instance_id"], "${var.managed_instance_id}")
        parent = block("ims", parent=True)
        defaults = parent["defaults"]
        self.assertEqual(defaults["location"], PROFILES["ims"].region)
        instance = parent["azurerm_mssql_managed_instance.main"]
        self.assertEqual(instance["license_type"], "LicenseIncluded")
        for field, name, expected in (
            ("sku_name", "sqlmi_sku", "GP_Gen5"),
            ("vcores", "sqlmi_vcores", 4),
            ("storage_size_in_gb", "sqlmi_storage_size_gb", 32),
        ):
            self.assertEqual(instance[field], "${var." + name + "}")
            self.assertEqual(defaults[name], expected)
        sql = block("zos", parent=True)
        self.assertEqual(sql["azurerm_mssql_database.main"]["sku_name"], "${var.database_sku}")
        self.assertEqual(sql["defaults"]["database_sku"], "S0")
        self.assertEqual(
            fixture("zos", "identity")["variables"][0]["location"], PROFILES["zos"].region
        )

    def test_rehearsal_and_release(self):
        path = ROOT / PROFILES["sap"].path / "profile.example.json"
        sample = json.loads(path.read_text(encoding="utf-8"))
        self.assertFalse(sample["ha"])
        self.assertEqual(sample["region"], PROFILES["sap"].region)
        self.assertCountEqual([host["role"] for host in sample["hosts"]], ["hana", "ascs", "pas"])
        defaults = block("sap", parent=True)["defaults"]
        sizes = [defaults[f"{role}_vm_size"] for role in ("hana", "ascs", "app")]
        self.assertEqual(sizes, ["Standard_E16s_v5", "Standard_D4s_v5", "Standard_D8s_v5"])
        release = fixture("aks-release", "access")["run"][0]["stage_specific_readers"]
        targets = release["variables"][0]["targets"]
        self.assertEqual(set(targets), {"staging", "production"})
        self.assertEqual(len({t["registry_id"] for t in targets.values()}), 2)

    def test_diagnostics_and_security(self):
        nsg = block("network-security")
        self.assertIsNone(nsg["defaults"]["log_analytics_workspace_id"])
        workspace = fixture("network-security", "network")["variables"][0]
        self.assertEqual(workspace["location"], PROFILES["network-security"].region)
        avd = block("avd-local")
        self.assertEqual(
            avd["azurerm_virtual_desktop_host_pool.local"]["maximum_sessions_allowed"], 10
        )
        for case, label in ((nsg, "nsg"), (avd, "health")):
            diag = case[f"azurerm_monitor_diagnostic_setting.{label}"]
            self.assertEqual(
                diag["log_analytics_workspace_id"], "${var.log_analytics_workspace_id}"
            )
        self.assertEqual(
            block("xdr")["azapi_resource.membership"]["parent_id"], "${var.workspace_id}"
        )
        policy = block("exchange")["azuread_conditional_access_policy.exchange"]
        users = policy["conditions"][0]["users"][0]
        self.assertEqual(users["included_groups"], ["${var.pilot_group_id}"])
        self.assertEqual(users["excluded_groups"], ["${var.emergency_group_id}"])
        budget = block("vending")["azurerm_consumption_budget_subscription.baseline"]
        self.assertEqual(budget["amount"], "${var.request.budgetAmount}")
        self.assertNotIn("budgetAmount", template("vending", "standalone")["inputs"])
        controls = ROOT / PROFILES["benchmark"].path / "controls.json"
        checks = json.loads(controls.read_text(encoding="utf-8"))
        self.assertEqual(
            {t for c in checks for t in c["resourceTypes"]},
            {"Microsoft.Compute/virtualMachines", "Microsoft.Storage/storageAccounts"},
        )

    def test_journal_hosts_are_references(self):
        for alias, host in (
            ("connected", "${var.host}"),
            ("edge", "site-journal.${var.context.runtime.kubernetes.namespace}.svc.cluster.local"),
        ):
            result = parse(PROFILES[alias].path)["main.tf"]["output"][0]["result"]["value"]
            self.assertEqual(result["resources"], [])
            self.assertEqual(result["values"]["host"], host)


def medium_lines(standalone):
    # Independent USD rates, with fixed capacity already paid in the shared case.
    month = 730 if standalone else 0
    days = D(365) / 12 if standalone else D(0)
    node = month * D("0.192")
    hubs = {"throughputUnitHours": month * D("0.03"), "ingressEvents": D("25.92") * D("0.028")}
    blobs = {"hotGBMonths": 10 * D("0.0184"), "blobWrites": D("0.05"), "blobReads": D("0.004")}
    logs = {"analyticsGB": (10 - 5) * D("2.76"), "retainedGBMonths": 0}
    return {
        "cdc": dict(**hubs, captureUnitHours=month * D("0.1")),
        "tic-export": dict(**hubs, firewallHours=month * D("1.75")),
        "ibm-mq": dict(
            **blobs,
            workerHours=month * (D("0.192") + D("3.5") * D("0.0137")),
            queueWrites=D("0.004"),
        ),
        "ims": {"vcoreHours": 4 * month * (D("0.152218") + D("0.099966"))},
        "zos": {"s0Hours": days * D("0.4839"), "nodeHours": node},
        "sap": {
            "rehearsalHours": (4 if standalone else 0) * (D("1.008") + D("0.192") + D("0.384"))
        },
        "skytap": blobs,
        "aks-release": {"nodeHours": 2 * node, "registryHours": 2 * days * D("0.6666")},
        "network-security": {"analyticsGB": (10 - 5) * D("2.30"), "retainedGBMonths": 0},
        "avd-local": dict(**logs, activeVcpuHours=4 * 160 * D("0.01")),
        "xdr": {"sentinelGB": 10 * D("4.76")},
        "exchange": logs,
        "vending": logs,
        "benchmark": {
            "serverHours": 730 * D("0.02"),
            "accountHours": 730 * D("0.0134"),
            "excessTransactions": 0,
            "scannedGB": 10 * D("0.15"),
        },
        "connected": {"cacheNodeHours": 2 * month * D("0.065")},
        "edge": {},
    }


class MediumQuotes(unittest.TestCase):
    def test_meters_with_zero_medium_quantity(self):
        for alias, ingestion, retention in (
            ("network-security", "2.30", "0.10"),
            ("exchange", "2.76", "0.12"),
        ):
            with self.subTest(alias=alias):
                request = template(alias, "incremental", "M")
                request["inputs"]["analyticsGB"]["prior"] = 5
                request["inputs"]["retainedGBMonths"]["quantity"] = 25
                expected = 10 * D(ingestion) + 25 * D(retention)
                self.assertEqual(estimate(request)["knownSubtotalUSD"], str(expected))

        request = template("benchmark", "incremental", "M")
        request["inputs"]["excessTransactions"]["quantity"] = 1_500_000
        lines = {line["key"]: line["monthlyUSD"] for line in estimate(request)["lines"]}
        self.assertEqual(lines["excessTransactions"], D("1.5") * D("0.1492"))

    def test_retail_lines_and_unresolved_totals(self):
        book = RateBook()
        for basis in ("standalone", "incremental"):
            cases = medium_lines(basis == "standalone")
            self.assertEqual(cases.keys(), PROFILES.keys())
            for alias, expected in cases.items():
                with self.subTest(alias=alias, basis=basis):
                    request = template(alias, basis, "M")
                    for fields in request["inputs"].values():
                        if "prior" in fields:
                            self.assertEqual(fields["prior"], 0)
                    result = estimate(request, book)
                    actual = {
                        line["key"]: line["monthlyUSD"]
                        for line in result["lines"]
                        if line["pricing"] == "retail"
                    }
                    self.assertEqual(actual, expected)
                    subtotal = sum(expected.values(), D(0)).quantize(
                        D("0.01"), rounding=ROUND_HALF_UP
                    )
                    self.assertEqual(
                        result["knownSubtotalUSD"], str(subtotal) if expected else None
                    )
                    self.assertEqual(result["pricedLines"], len(expected))
                    self.assertIsNone(result["totalUSD"])
                    self.assertEqual({issue["kind"] for issue in result["issues"]}, {"missing"})
