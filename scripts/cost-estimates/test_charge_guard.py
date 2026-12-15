"""Compare published inputs to Terraform and independently check key capacity charges."""

import os
import unittest
from collections import Counter
from decimal import Decimal
from pathlib import Path
from unittest.mock import patch

import batch
import calculator_coverage as checks
import inventory
import publish
import sizing


def inventory_roots():
    """Find orphan imports too, without descending into provider caches or archives."""
    for parent, dirs, files in os.walk(inventory.ROOT):
        dirs[:] = [name for name in dirs if not name.startswith((".", "_"))]
        folder = Path(parent)
        if folder.parts[-2:] == ("examples", "cost-estimate") and "inventory.csv" in files:
            yield folder.parents[1].relative_to(inventory.ROOT).as_posix()


def pricing_inputs(row):
    # Ignore empty CSV columns and compare Notes by their effect on sizing.
    fields = {k: str(v) for k, v in row.items() if v not in (None, "")}
    fields["Notes"] = sizing.usage_fields(fields)
    return fields


def pilot_inputs(row):
    """The retained pilot uses local IDs, its own labels and 2M messages per day."""
    fields = pricing_inputs(row)
    fields["ResourceId"] = fields["ResourceId"].removeprefix(batch.PILOT + "/")
    del fields["ScenarioName"]
    if fields["ServiceId"] == "Mgmt_LogAnalytics":
        fields["ResourceId"] += "[0]"
    if fields["ServiceId"] == "Web_SignalR":
        fields["MessagesMillions"] = str(2 * 730 / 24)
        fields["Notes"] = ("MessagesMillions",)
    return fields


def hourly_meter(resource):
    """Only assert fees for the supported networking configurations."""
    kind, attrs = resource["type"], resource["attrs"]
    if kind == "azurerm_network_ddos_protection_plan":
        return "Starter_DDoSPlan"
    if kind == "azurerm_private_endpoint" and attrs.get("sku", "Standard") == "Standard":
        return "Starter_PrivateEndpoint"
    if (
        kind == "azurerm_nat_gateway"
        and attrs.get("sku_name") == "Standard"
        and resource["region"] in ("eastus", "eastus2", "westus2", "centralus")
    ):
        return "Starter_NatGateway"
    if (
        kind == "azurerm_public_ip"
        and attrs.get("sku") == "Standard"
        and attrs.get("allocation_method") == "Static"
        and attrs.get("sku_tier", "Regional") == "Regional"
        and attrs.get("ip_version", "IPv4") == "IPv4"
        and "public_ip_prefix_id" not in attrs
    ):
        return "Starter_PublicIPv4"
    return None


def fixed(service, quantity=730, region="eastus2"):
    return {"ServiceId": "Starter_" + service, "Region": region, "Quantity": quantity}


def linux(sku, count=1, region="eastus2", service="Compute_VM"):
    return {
        "ServiceId": service,
        "Region": region,
        "SkuOrTier": sku,
        "OperatingSystem": "Linux",
        "InstanceCount": count,
        "HoursPerMonth": 730,
    }


LOGS = {
    "ServiceId": "Mgmt_LogAnalytics",
    "Region": "eastus2",
    "SkuOrTier": "Pay-As-You-Go",
    "IngestedGB": 10,
}


class ChargeGuardTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        roots, _ = inventory.cases()
        cls.parsed = {
            case: inventory.extract(case, folder, inventory.parse(folder))
            for case, folder in roots.items()
        }
        # Apply the same Terraform mapping to the pilot without republishing it.
        with patch.object(batch, "PILOT", None):
            cls.generated = batch.build(cls.parsed)

    def test_every_root_and_charge_matches_the_current_terraform(self):
        catalog = checks.read_csv(publish.CAT / "cost-estimates.csv")
        self.assertEqual(self.parsed.keys(), self.generated.keys())
        self.assertCountEqual(self.generated.keys(), [row["Path"] for row in catalog])
        priced = {case for case, item in self.generated.items() if item["records"]}
        self.assertSetEqual(priced, set(inventory_roots()))
        for summary in catalog:
            case = summary["Path"]
            with self.subTest(case=case):
                item = self.generated[case]
                rows = [rec["data"] for rec in item["records"]]
                self.assertEqual(summary["Kind"], item["group"])
                self.assertEqual(summary["Status"], "Partial" if rows else "Blocked")
                self.assertEqual(summary["PricedRows"], str(len(rows)))
                services = sorted({row["ServiceId"] for row in rows})
                self.assertEqual(summary["Services"], " / ".join(services))
                self.assertEqual(len({row["ResourceId"] for row in rows}), len(rows))
                normalize = pilot_inputs if case == batch.PILOT else pricing_inputs
                expected = [normalize(row) for row in rows]
                actual = [pricing_inputs(row) for row in checks.inventory(case)]
                if case == batch.PILOT:
                    for row in actual:
                        del row["ScenarioName"]
                self.assertCountEqual(actual, expected)

    def test_payg_file_usage_respects_the_attached_share_quota(self):
        quotas = {}
        for case, (resources, *_) in self.parsed.items():
            for row in checks.inventory(case):
                if row["ServiceId"] != "Storage_Accounts" or row["AccountKind"] != "FileStorage":
                    continue
                with self.subTest(case=case):
                    account = row["ResourceId"].removeprefix(case + "/")
                    (share,) = [
                        r
                        for r in resources
                        if r["type"] == "azurerm_storage_share"
                        and r["attrs"].get("account_address") == account
                    ]
                    self.assertEqual(share["count"], 1)
                    quota = share["attrs"]["quota"]
                    quotas[row["ResourceId"]] = quota
                    for size, factor in sizing.FACTORS.items():
                        scaled = sizing.resized(row, size)
                        self.assertEqual(Decimal(scaled["CapacityGB"]), min(10 * factor, quota))
                        self.assertEqual(Decimal(scaled["Transactions10K"]), factor)
        self.assertEqual(quotas, sizing.FILE_SHARE_QUOTAS_GIB)

    def test_model_usage_matches_the_version_and_billing_scope(self):
        models = {
            ("gpt-4o", "2024-11-20"): {
                "Starter_GPT4oInput": 1_000_000,
                "Starter_GPT4oOutput": 250_000,
            },
            ("gpt-4o-mini", "2024-07-18"): {
                "Starter_MiniInput": 1_000_000,
                "Starter_MiniOutput": 250_000,
            },
            ("text-embedding-3-large", "1"): {"Starter_Embedding": 1_000_000},
        }
        observed = Counter()
        for case, (resources, *_) in self.parsed.items():
            for resource in resources:
                if resource["type"] != "azurerm_cognitive_deployment":
                    continue
                address = case + "/" + resource["address"]
                with self.subTest(address=address):
                    (model,) = resource["attrs"]["model"]
                    (sku,) = resource["attrs"]["sku"]
                    pin = model["name"], model["version"]
                    rows = [
                        row for row in checks.inventory(case) if checks.resource(row) == address
                    ]
                    self.assertEqual(model["format"], "OpenAI")
                    self.assertEqual(sku["name"], "Standard")
                    self.assertEqual(resource["count"], 1)
                    self.assertIn(resource["region"], ("eastus", "eastus2"))
                    observed[pin[0]] += 1
                    if pin == ("gpt-5.1", "2025-11-13"):
                        # A deployment called gpt-4o can point to a different model.
                        self.assertFalse(rows)
                        continue
                    self.assertIn(pin, models)
                    self.assertTrue(all(r["Region"] == resource["region"] for r in rows))
                    for size, factor in sizing.FACTORS.items():
                        self.assertCountEqual(
                            [
                                (r["ServiceId"], Decimal(sizing.resized(r, size)["Quantity"]))
                                for r in rows
                            ],
                            [(service, count * factor) for service, count in models[pin].items()],
                        )
        self.assertEqual(
            observed, {"gpt-4o": 10, "gpt-4o-mini": 1, "text-embedding-3-large": 7, "gpt-5.1": 2}
        )

    def test_resolved_network_capacity_in_every_root(self):
        # These fixed fees are owed per instance even with no example traffic.
        for case, (resources, *_) in self.parsed.items():
            rows = [r["data"] for r in self.generated[case]["records"]]
            for resource in resources:
                service = hourly_meter(resource)
                if not service or not resource["region"]:
                    continue
                address = case + "/" + resource["address"]
                with self.subTest(address=address):
                    hours = [
                        (row["Region"], row["Quantity"])
                        for row in rows
                        if checks.resource(row) == address and row["ServiceId"] == service
                    ]
                    self.assertEqual(hours, [(resource["region"], 730 * resource["count"])])

    def test_limited_estimates_still_lack_reviewed_capacity_inputs(self):
        # A refreshed CSV can agree with a mapper that ignored a newly enabled
        # resource. Revisit exclusions even when the mapper emits no charge.
        free_plans = {
            "bot_channels_registration": ("sku", "F0"),
            "notification_hub_namespace": ("sku_name", "Free"),
            "static_web_app": ("sku_tier", "Free"),
            "web_pubsub": ("sku", "Free_F1"),
        }
        review_if_enabled = {
            "backup_protected_vm",
            "eventhub_namespace",
            "key_vault_managed_hardware_security_module",
            "kubernetes_cluster",
            "lb_rule",
            "linux_virtual_machine",
            "linux_virtual_machine_scale_set",
            "managed_disk",
            "netapp_pool",
            "network_manager_deployment",
            "private_endpoint",
            "service_plan",
            "site_recovery_replicated_vm",
            "traffic_manager_external_endpoint",
            "windows_virtual_machine",
            "windows_virtual_machine_scale_set",
        }
        for row in checks.read_csv(publish.CAT / "cost-estimates.csv"):
            if row["Scope"] not in {"No priced rows", "Logs or secrets only", "Log ingestion only"}:
                continue
            case = row["Path"]
            for resource in self.parsed[case][0]:
                kind = resource["type"].removeprefix("azurerm_")
                attrs = resource["attrs"]
                with self.subTest(case=case, address=resource["address"]):
                    self.assertNotIn(kind, review_if_enabled, "Review newly enabled capacity")
                    if kind in free_plans:
                        field, expected = free_plans[kind]
                        self.assertEqual(attrs.get(field), expected)
                    if kind.startswith(("cosmosdb_sql_", "cosmosdb_mongo_")):
                        self.assertIsNone(attrs.get("throughput"))
                        self.assertFalse(attrs.get("autoscale_settings"))
                    if kind == "cosmosdb_postgresql_cluster":
                        self.assertEqual(attrs.get("node_vcores"), 2)
                        self.assertEqual(attrs.get("node_storage_quota_in_mb"), 128 * 1024)
                    if kind == "express_route_circuit":
                        self.assertIsNone(attrs.get("peering_location"))
                    if kind == "security_center_subscription_pricing":
                        self.assertIsNone(attrs.get("subplan"))

    def assert_components(self, case, expected):
        """Independent expectations survive a regeneration with a broken mapping."""
        actual = {}
        for record in self.generated[case]["records"]:
            row = record["data"].copy()
            address = row.pop("ResourceId").removeprefix(case + "/azurerm_")
            self.assertNotIn(address, actual)
            self.assertEqual(row.pop("ScenarioName"), case)
            self.assertEqual(row.pop("Currency"), "USD")
            row.pop("Notes")
            self.assertEqual(record["basis"], "example" if row == LOGS else "capacity")
            actual[address] = row
        self.assertCountEqual(actual.keys(), expected.keys())
        for address, fields in expected.items():
            self.assertEqual(actual[address], fields, address)

    def test_only_the_fleet_with_a_hub_pays_for_aks_management(self):
        self.assert_components(
            "compute/aks-fleet-manager",
            {
                "kubernetes_fleet_manager.main": {
                    "ServiceId": "Containers_AKS",
                    "Region": "eastus2",
                    "SkuOrTier": "Standard",
                    "UptimeSlaHours": 730,
                },
                "log_analytics_workspace.main": LOGS,
            },
        )
        self.assert_components(
            "compute/azure-kubernetes-fleet", {"log_analytics_workspace.main": LOGS}
        )

    def test_three_vmware_hosts(self):
        self.assert_components(
            "hybrid/azure-vmware-solution",
            {
                "vmware_private_cloud.main": fixed("AV36", 3 * 730),
                "log_analytics_workspace.main": LOGS,
            },
        )

    def test_signalr_pilot_capacity(self):
        self.assert_components(
            batch.PILOT,
            {
                "signalr_service.main": {
                    "ServiceId": "Web_SignalR",
                    "Region": "eastus2",
                    "SkuOrTier": "Standard",
                    "UnitDays": 730 / 24,
                },
                "service_plan.main": linux("B1", service="Web_AppServiceLinux"),
                "log_analytics_workspace.main": LOGS,
            },
        )

    def test_one_ddos_network_plan_per_deployment(self):
        shared = {
            "network_ddos_protection_plan.main": fixed("DDoSPlan"),
            "log_analytics_workspace.main": LOGS,
        }
        self.assert_components("security/azure-ddos-ip-protection", shared)
        self.assert_components(
            "networking/ddos-protection", {**shared, "public_ip.web": fixed("PublicIPv4")}
        )

    def test_sap_oracle_two_zones_and_four_disks_per_database(self):
        expected = {}
        disks = {"data": "P30", "redo_a": "P10", "redo_b": "P10", "recovery": "P40"}
        for zone in (1, 2):
            for role in ("dispatcher", "application", "central", "database", "observer"):
                sku = "Standard_E32ds_v5" if role == "database" else "Standard_D8s_v5"
                expected[f'linux_virtual_machine.host["{role}-{zone}"]'] = linux(sku)
            for disk, tier in disks.items():
                expected[f'managed_disk.oracle["{zone}-{disk}"]'] = fixed(f"Disk{tier}LRS", 1)
        self.assert_components("industry/sap-on-azure/oracle-production", expected)

    def test_wan_inspection_and_dual_circuits_per_hub(self):
        expected = {"log_analytics_workspace.network": LOGS}
        for hub in range(1, 5):
            region = "eastus2" if hub <= 2 else "westus2"
            for address, service in (
                ("public_ip.nat", "PublicIPv4"),
                ("nat_gateway.security", "NatGateway"),
                ("lb.inspection", "RegionalLoadBalancer"),
                ("virtual_hub.hubs", "WanHub"),
            ):
                expected[f'{address}["hub{hub}"]'] = fixed(service, region=region)
            expected[f'linux_virtual_machine_scale_set.inspection["hub{hub}"]'] = linux(
                "Standard_D4s_v5", 2, region
            )
            expected[f'express_route_gateway.hubs["hub{hub}"]'] = fixed(
                "WanExpressRouteScale", 2 * 730, region
            )
            for circuit in ("primary", "backup"):
                address = f'express_route_connection.circuits["hub{hub}-{circuit}"]'
                expected[address] = fixed("WanExpressRouteConnection", region=region)
        self.assert_components("networking/virtual-wan/massive-scale", expected)
