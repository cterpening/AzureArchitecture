"""Keep regional copies, shared grants and chargeable endpoints distinct."""

import unittest
from copy import deepcopy

import batch
import inventory


def extract(case):
    folder = case + "/terraform"
    rows, gaps, _, _ = inventory.extract(case, folder, inventory.parse(folder))
    return rows, gaps


def find(rows, kind):
    return next(row for row in rows if row["type"] == "azurerm_" + kind)


class RegionalTests(unittest.TestCase):
    def test_charge_only_enabled_standard_web_tests(self):
        kind = "application_insights_standard_web_test"
        devops, _ = extract("devops/cicd-pipeline-azure-devops")
        test = find(devops, kind)
        self.assertNotIn("enabled", test["attrs"])
        self.assertFalse(batch.mapping(test, devops)[0])
        for enabled in (False, None, "${var.enabled}"):
            test["attrs"]["enabled"] = enabled
            self.assertFalse(batch.mapping(test, devops)[0])
        test["attrs"]["enabled"] = True
        (charge,), _ = batch.mapping(test, devops)
        self.assertEqual(charge[1], {"AvailabilityTests": 17520})
        health, _ = extract("reliability/health-endpoint-monitoring")
        (charge,), _ = batch.mapping(find(health, kind), health)
        self.assertEqual(charge[1], {"AvailabilityTests": 26280})

    def test_container_group_minimum_and_rounding_precede_duration(self):
        rows, _ = extract("compute/container-instances")
        init = next(r for r in rows if r["address"] == "azurerm_container_group.init")

        def quantities(containers):
            item = deepcopy(init)
            item["attrs"]["container"] = [dict(cpu=cpu, memory=gb) for cpu, gb in containers]
            return [charge[1] for charge in batch.mapping(item, rows)[0]]

        (charge,), _ = batch.mapping(init, rows)
        self.assertEqual(charge[1], dict(SkuOrTier="Standard", VcpuHours=1, MemoryGBHours=1))
        for undersized in ([(1, 0.5)], [(0.5, 1)], [(0.5, 0.5)]):
            self.assertEqual(quantities(undersized), [])
        self.assertEqual(
            quantities([(0.5, 0.8), (0.5, 0.4)]),
            [dict(SkuOrTier="Standard", VcpuHours=1, MemoryGBHours=1.2)],
        )
        self.assertEqual(
            quantities([(1.3, 2.15)]),
            [dict(SkuOrTier="Standard", VcpuHours=2, MemoryGBHours=2.2)],
        )

    def test_fabric_azapi_charges_only_hot_lrs_hierarchical_storage(self):
        case = "data/microsoft-fabric-analytics"
        folder = case + "/terraform"
        rows, *_ = inventory.extract(
            case, folder, inventory.parse(folder), example_override="terraform.tfvars.example"
        )
        account = next(r for r in rows if r["address"] == "azapi_resource.product")
        child = next(r for r in rows if r["address"] == "azapi_resource.published")
        self.assertFalse(batch.mapping(child, rows)[0])
        (charge,), _ = batch.mapping(account, rows)
        self.assertEqual(charge[:3], ("Starter_LakeHotLRS", {"Quantity": 10}, "example"))
        for prop in ({"accessTier": "Cool"}, {"isSftpEnabled": True}, {"isNfsV3Enabled": True}):
            changed = deepcopy(account)
            changed["attrs"]["body"]["properties"].update(prop)
            self.assertFalse(batch.mapping(changed, rows)[0])
        account["attrs"]["body"]["sku"]["name"] = "Standard_GRS"
        self.assertFalse(batch.mapping(account, rows)[0])

    def test_event_grid_queue_charge_requires_the_declared_delivery_path(self):
        rows, _ = extract("integration/azure-event-grid")
        queue = find(rows, "storage_queue")
        self.assertFalse(batch.mapping(find(rows, "storage_account"), rows)[0])
        (charge,), _ = batch.mapping(queue, rows)
        self.assertEqual(charge[:3], ("Starter_QueuePuts", {"Quantity": 500_000}, "example"))
        for kind, key, value in (
            ("storage_account", "account_tier", "Premium"),
            ("storage_account", "account_replication_type", "GRS"),
            ("storage_account", "account_kind", "Storage"),
            ("storage_queue", "account_address", None),
            ("eventgrid_event_subscription", "queue_ref", "azurerm_storage_queue.other"),
            ("eventgrid_event_subscription", "account_ref", None),
            ("eventgrid_event_subscription", "topic_ref", None),
            ("eventgrid_event_subscription", "advanced_filter", [{}]),
        ):
            with self.subTest(kind=kind, key=key):
                changed = deepcopy(rows)
                find(changed, kind)["attrs"][key] = value
                self.assertFalse(batch.mapping(find(changed, "storage_queue"), changed)[0])
        for kind in ("eventgrid_event_subscription", "eventgrid_topic", "storage_queue"):
            self.assertFalse(batch.mapping(queue, [*rows, find(rows, kind)])[0])
        mixed, _ = extract("compute/container-apps-jobs")
        self.assertFalse(batch.mapping(find(mixed, "storage_queue"), mixed)[0])
        (blob,), _ = batch.mapping(find(mixed, "storage_account"), mixed)
        self.assertEqual(blob[0], "Storage_Accounts")

    def test_failover_group_creates_one_licensed_copy_in_partner_region(self):
        rows, _ = extract("disaster-recovery/sql-auto-failover")
        group = find(rows, "mssql_failover_group")
        charges, gaps = batch.mapping(group, rows)
        self.assertEqual(
            [row[0] for row in charges],
            ["DB_SqlDatabase", "Starter_SqlGPLicense", "Starter_SqlGPStorage"],
        )
        self.assertEqual([row[1]["Region"] for row in charges], ["westus2"] * 3)
        self.assertEqual(charges[0][1]["ComputeVcores"], 2)
        self.assertEqual(charges[1][1]["Quantity"], 1460)
        self.assertEqual(charges[2][1]["Quantity"], 41.6)
        self.assertTrue(any("standby" in gap for gap in gaps))
        for key, value in (
            ("partners", ["azurerm_mssql_server.primary"]),
            ("partners", [None]),
            ("database_refs", [None]),
            ("source_server", "unrelated"),
        ):
            changed = deepcopy(rows)
            g = find(changed, "mssql_failover_group")
            g["attrs"][key] = value
            self.assertFalse(batch.mapping(g, changed)[0])
        db = find(rows, "mssql_database")
        self.assertFalse(batch.mapping(group, [*rows, db])[0])
        for key, value in (
            ("max_size_gb", 128),
            ("zone_redundant", True),
            ("zone_redundant", None),
        ):
            changed = deepcopy(rows)
            find(changed, "mssql_database")["attrs"][key] = value
            custom, _ = batch.mapping(find(changed, "mssql_failover_group"), changed)
            self.assertEqual([row[0] for row in custom], ["DB_SqlDatabase", "Starter_SqlGPLicense"])
        db["attrs"]["license_type"] = "BasePrice"
        self.assertFalse(batch.mapping(group, rows)[0])

    def test_streaming_units_require_a_supported_tier_and_quantity(self):
        rows, _ = extract("data/stream-analytics")
        job = find(rows, "stream_analytics_job")
        self.assertNotIn("sku_name", job["attrs"])
        for units in (1, 3, 6, 12):
            job["attrs"]["streaming_units"] = units
            (charge,), _ = batch.mapping(job, rows)
            self.assertEqual(charge[1]["Tier"], "Standard")
            self.assertEqual(charge[1]["StreamingUnits"], units)
        for change in (
            {"sku_name": "StandardV2", "streaming_units": 3},
            {"sku_name": "StandardV2", "streaming_units": 7},
            {"sku_name": "StandardV2", "streaming_units": 10},
            {"sku_name": None},
            {"stream_analytics_cluster_id": None},
            {"streaming_units": 0},
            {"streaming_units": 2},
            {"streaming_units": True},
        ):
            changed = dict(job, attrs={**job["attrs"], **change})
            with self.subTest(change=change):
                charges, gaps = batch.mapping(changed, rows)
                self.assertFalse(charges)
                self.assertTrue(gaps)

    def test_multi_write_counts_each_dedicated_container_in_each_region(self):
        rows, unresolved = extract("data/cosmos-db-multi-region")
        self.assertFalse(unresolved)
        account = find(rows, "cosmosdb_account")
        containers = [r for r in rows if r["type"] == "azurerm_cosmosdb_sql_container"]
        self.assertEqual([r["attrs"]["throughput"] for r in containers], [400, 400])
        for value, expected in ((400, 8), (600, 10)):
            containers[0]["attrs"]["throughput"] = value
            charges, _ = batch.mapping(account, rows)
            self.assertEqual([r[1]["Region"] for r in charges], ["eastus", "westus"])
            for service, inputs, basis, _ in charges:
                self.assertEqual((service, basis), ("DB_CosmosDB", "capacity"))
                self.assertEqual(inputs["MultiRegionWrites"], "Yes")
                self.assertEqual(inputs["ProvisionedRUBlocks"], expected)
                self.assertEqual(inputs["HoursPerMonth"], 730)

    def test_incomplete_or_conflicting_throughput_is_not_guessed(self):
        original, _ = extract("data/cosmos-db-multi-region")
        for value in (None, 100, 450, True, 400.1):
            rows = deepcopy(original)
            find(rows, "cosmosdb_sql_container")["attrs"]["throughput"] = value
            self.assertFalse(batch.mapping(find(rows, "cosmosdb_account"), rows)[0])
        for key, value in (
            ("free_tier_enabled", True),
            ("capabilities", [{"name": "EnableServerless"}]),
            ("geo_location", [{"location": "eastus"}, {"location": "East US"}]),
            (
                "geo_location",
                [{"location": "eastus"}, {"location": "westus", "zone_redundant": True}],
            ),
            ("multiple_write_locations_enabled", None),
        ):
            rows = deepcopy(original)
            account = find(rows, "cosmosdb_account")
            account["attrs"][key] = value
            self.assertFalse(batch.mapping(account, rows)[0])
        find(original, "cosmosdb_sql_database")["attrs"]["throughput"] = 400
        self.assertFalse(batch.mapping(find(original, "cosmosdb_account"), original)[0])

    def test_only_enabled_supported_azure_endpoints_get_both_monitor_meters(self):
        rows, _ = extract("web/multi-region-web-app")
        profile = find(rows, "traffic_manager_profile")
        endpoint = find(rows, "traffic_manager_azure_endpoint")
        for enabled, always, expected in (
            (True, False, [2, 2]),
            (False, False, [1, 1]),
            (True, True, [2, 1]),
        ):
            endpoint["attrs"].update(enabled=enabled, always_serve_enabled=always)
            charges, _ = batch.mapping(profile, rows)
            self.assertEqual(
                [r[0] for r in charges], ["Starter_TrafficMonitor", "Starter_TrafficMonitorHTTPS"]
            )
            self.assertEqual([r[1]["Quantity"] for r in charges], expected)
        for r in rows:
            if r["type"] == "azurerm_traffic_manager_azure_endpoint":
                r["attrs"]["always_serve_enabled"] = True
        (basic,) = batch.mapping(profile, rows)[0]
        self.assertEqual((basic[0], basic[1]["Quantity"]), ("Starter_TrafficMonitor", 2))
        endpoint["attrs"]["enabled"] = None
        self.assertFalse(batch.mapping(profile, rows)[0])
        endpoint["attrs"]["enabled"] = True
        profile["attrs"]["monitor_config"][0]["interval_in_seconds"] = 10
        self.assertFalse(batch.mapping(profile, rows)[0])
        rows, _ = extract("networking/traffic-manager")
        charges, gaps = batch.mapping(find(rows, "traffic_manager_profile"), rows)
        self.assertFalse(charges)
        self.assertIn("B1", gaps[0])
        rows, _ = extract("reliability/deployment-stamps")
        charges, gaps = batch.mapping(find(rows, "traffic_manager_profile"), rows)
        self.assertFalse(charges)
        self.assertIn("one native App Service endpoint per region", gaps[0])

    def test_external_front_door_targets_pay_one_azure_basic_check_each(self):
        for case in (
            "networking/front-door-private-link/mission-critical-http/global",
            "networking/front-door-waf/multi-cdn-content",
        ):
            with self.subTest(case=case):
                rows, _ = extract(case)
                (edge,) = [
                    r for r in rows if r["type"] == "azurerm_traffic_manager_external_endpoint"
                ]
                (charge,) = batch.mapping(edge, rows)[0]
                self.assertEqual(charge[0], "Starter_TrafficMonitor")
                self.assertEqual(charge[1], {"Region": "Global", "Quantity": 1})
                self.assertEqual(charge[2], "capacity")
                self.assertIsNone(edge["attrs"]["target"])
                for change in (
                    {"enabled": False},
                    {"enabled": None},
                    {"always_serve_enabled": False},
                    {"front_door_monitor_profile": "missing"},
                ):
                    candidate = dict(edge, attrs={**edge["attrs"], **change})
                    self.assertFalse(batch.mapping(candidate, rows)[0])
                for nested in (
                    r for r in rows if r["type"] == "azurerm_traffic_manager_nested_endpoint"
                ):
                    self.assertFalse(nested["attrs"]["enabled"])
                    charges, gaps = batch.mapping(nested, rows)
                    self.assertFalse(charges)
                    self.assertIn("disabled", gaps[0])
