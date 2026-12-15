"""Protect the assumptions behind the application quantities and regional alternatives."""

import unittest
from pathlib import Path

import application_demand as apps
import workload_ranges as ranges


class ApplicationTests(unittest.TestCase):
    def test_application_inventory(self):
        for path, resource, settings in [
            (
                "ai-ml/azure-bot-service",
                "bot_channels_registration",
                {"sku": "F0", "endpoint": "https://placeholder.azurewebsites.net/api/messages"},
            ),
            (
                "ai-ml/cognitive-services",
                "cognitive_account",
                {"kind": "CognitiveServices", "sku_name": "S0"},
            ),
            (
                "compute/azure-hpc-cache",
                "hpc_cache",
                {"sku_name": "Standard_2G", "cache_size_in_gb": 3072},
            ),
            (
                "database/cosmos-db-postgresql",
                "cosmosdb_postgresql_cluster",
                {"node_count": 2, "ha_enabled": False},
            ),
            (
                "database/cosmos-mongodb",
                "cosmosdb_account",
                {"kind": "MongoDB", "capabilities": [{"name": "EnableMongo"}]},
            ),
            ("database/mariadb", "mariadb_server", {"storage_mb": 5120, "auto_grow_enabled": True}),
            (
                "integration/azure-communication-services",
                "communication_service",
                {"data_location": "United States"},
            ),
            ("web/static-website", "static_web_app", {"sku_tier": "Free", "sku_size": "Free"}),
        ]:
            with self.subTest(path=path):
                _, attrs = apps.resource(path, resource)
                self.assertEqual({k: attrs[k] for k in settings}, settings)
        _, fleet = apps.resource("compute/azure-kubernetes-fleet", "kubernetes_fleet_manager")
        self.assertNotIn("hub_profile", fleet)
        for scope in ["database", "collection"]:
            _, attrs = apps.resource("database/cosmos-mongodb", "cosmosdb_mongo_" + scope)
            self.assertTrue({"throughput", "autoscale_settings"}.isdisjoint(attrs))

    def test_illustrative_quantities(self):
        results = {}
        for row in apps.scenarios():
            self.assertNotIn("usd", row)
            results.setdefault(row["driver"], []).append(row["quantity"])
        self.assertEqual(
            results,
            {
                "Additional bot hosting": [0, 730],
                "Image analysis input": [10000, 100000],
                "Working set for migration": [1536, 6144],
                "Incremental member nodes": [0, 1460],
                "Source scanning time": [2, 15],
                "Migration inventory in vCores": [2, 4],
                "Migration inventory in MB": [131072, 262144],
                "Provisioned throughput for comparison": [292000, 2920000],
                "Storage for migration": [5420, 8120],
                "Voice participation": [2000, 200000],
                "Static content transfer": [10, 200],
            },
        )

    def test_region_and_retention_replacements(self):
        path = Path("security/azure-payment-hsm/terraform/azure-payment-hsm.tf")
        self.assertIn('name = "payShield10K_LMK1_CPS60"', (ranges.ROOT / path).read_text())
        prices = {}
        for row in ranges.monitored_services():
            self.assertEqual(row["Treatment"], "Replacement")
            prices.setdefault(row["Path"], []).append(row["MonthlyUSD"])
        self.assertEqual(
            prices,
            {
                "security/azure-attestation": ["0.00", "69.00"],
                "governance/waf-governance": ["0.70", "75.98"],
                "security/azure-payment-hsm": ["2055.50", "4099.50"],
            },
        )
