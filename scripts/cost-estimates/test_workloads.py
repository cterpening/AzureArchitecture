"""Offline checks for workload sizing, unit conversions and exact SKU selection."""

import unittest
from copy import deepcopy

import disks
import inventory
import profiles
import workloads


def resources(case):
    folder = case + "/terraform" if (inventory.ROOT / case / "terraform").is_dir() else case
    return inventory.extract(case, folder, inventory.parse(folder))[0]


def find(rows, kind):
    (item,) = [r for r in rows if r["type"] == "azurerm_" + kind]
    return item


def quantities(result):
    """Compare complete row lists so accidental extra or repeated charges fail."""
    rows, _ = result
    return sorted((name, inputs["Quantity"], basis) for name, inputs, basis, _ in rows)


class WorkloadTests(unittest.TestCase):
    def test_cassandra_counts_shared_throughput_once_per_region(self):
        rows = resources("database/azure-cosmosdb-cassandra")
        account = find(rows, "cosmosdb_account")
        child = find(rows, "cosmosdb_cassandra_keyspace")
        for count in (1, 3):
            child["count"] = count
            mapped, _ = workloads.map_resource(account, rows)
            expected = [
                ("DB_CosmosDB", region, 4 * count, 730, "No", "capacity")
                for region in ("eastus2", "westus2")
            ]
            self.assertEqual(
                sorted(
                    (
                        name,
                        a["Region"],
                        a["ProvisionedRUBlocks"],
                        a["HoursPerMonth"],
                        a["MultiRegionWrites"],
                        basis,
                    )
                    for name, a, basis, _ in mapped
                ),
                expected,
            )
        self.assertIsNone(workloads.map_resource(account, [*rows, account]))
        child["attrs"]["autoscale_settings"] = [{"max_throughput": 4000}]
        self.assertIsNone(workloads.map_resource(account, rows))

    def test_unknown_or_incompatible_cosmos_settings_do_not_select_single_write(self):
        rows = resources("database/azure-cosmosdb-cassandra")
        account = find(rows, "cosmosdb_account")
        for key, value in (
            ("capabilities", None),
            ("capabilities", [{"name": "EnableServerless"}]),
            ("multiple_write_locations_enabled", True),
            ("free_tier_enabled", True),
            ("geo_location", [{"location": "East US"}, {"location": "eastus"}]),
            ("geo_location", [{"location": "eastus", "zone_redundant": True}]),
            ("geo_location", [{"location": None}]),
        ):
            with self.subTest(key=key, value=value):
                modified = deepcopy(account)
                modified["attrs"][key] = value
                self.assertIsNone(workloads.map_resource(modified, rows))

    def test_manual_jobs_use_replica_seconds_and_separate_gib_seconds(self):
        case = "compute/azure-container-apps-jobs"
        for suffix, cpu, memory in (("", 0.5, 1), ("/raincode-compiler", 1, 2)):
            rows = resources(case + suffix)
            job = find(rows, "container_app_job")
            for copies in (1, 2):
                job["count"] = copies
                seconds = copies * 1000 * 60
                self.assertEqual(
                    quantities(workloads.map_resource(job, rows)),
                    [
                        ("Starter_JobCPU", seconds * cpu, "example"),
                        ("Starter_JobMemory", seconds * memory, "example"),
                    ],
                )

    def test_manual_job_rejects_unresolved_profiles_and_invalid_resource_sizes(self):
        rows = resources("compute/azure-container-apps-jobs/raincode-compiler")
        job = find(rows, "container_app_job")
        for key, value in (
            ("workload_profile_name", None),
            ("workload_profile_name", "Dedicated"),
            ("manual_trigger_config", []),
            ("memory", "0Gi"),
            ("memory", "2GB"),
            ("cpu", True),
            ("cpu", 0),
            ("cpu", float("inf")),
            ("cpu", None),
        ):
            with self.subTest(key=key, value=value):
                modified = deepcopy(job)
                target = modified["attrs"]
                if key in ("cpu", "memory"):
                    target = target["template"][0]["container"][0]
                target[key] = value
                self.assertIsNone(workloads.map_resource(modified, rows))

    def test_data_factory_uses_raw_runs_and_billed_diu_hours(self):
        rows = resources("data/azure-data-factory")
        factory = find(rows, "data_factory")
        self.assertEqual(
            quantities(workloads.map_resource(factory, rows)),
            [
                ("Starter_AzureActivities", 1000, "example"),
                ("Starter_AzureCopy", 40, "example"),
            ],
        )
        definitions = {p[0]: p for p in profiles.PROFILES}
        self.assertEqual(definitions["Starter_AzureActivities"][5], "1K")
        self.assertEqual(definitions["Starter_AzureCopy"][5], "1 Hour")
        for mode in (True, None):
            factory["attrs"]["managed_virtual_network_enabled"] = mode
            self.assertIsNone(workloads.map_resource(factory, rows))

    def test_dns_commercial_zone_and_wan_hub_counts(self):
        rows = resources("networking/dns-private-resolver")
        definitions = {p[0]: p for p in profiles.PROFILES}
        for suffix, key in (
            ("inbound_endpoint", "Inbound"),
            ("outbound_endpoint", "Outbound"),
            ("dns_forwarding_ruleset", "Ruleset"),
        ):
            endpoint = find(rows, "private_dns_resolver_" + suffix)
            name = "Starter_DNS" + key
            self.assertEqual(
                quantities(workloads.map_resource(endpoint, rows)), [(name, 1, "capacity")]
            )
            self.assertEqual(definitions[name][6], "Zone 1")
            self.assertIsNone(workloads.map_resource(dict(endpoint, region=None), rows))
        rows = resources("networking/virtual-wan/massive-scale")
        hubs = [r for r in rows if r["type"] == "azurerm_virtual_hub"]
        self.assertEqual(len(hubs), 4)
        for hub in hubs:
            self.assertEqual(
                quantities(workloads.map_resource(hub, rows)), [("Starter_WanHub", 730, "capacity")]
            )
            self.assertIsNone(workloads.map_resource(dict(hub, attrs={"sku": "Basic"}), rows))

    def test_ddos_charges_the_plan_once_across_attached_networks(self):
        rows = resources("security/azure-ddos-ip-protection")
        plan = find(rows, "network_ddos_protection_plan")
        network = find(rows, "virtual_network")
        self.assertIsNone(workloads.map_resource(network, rows))
        self.assertEqual(
            quantities(workloads.map_resource(plan, [*rows, network])),
            [("Starter_DDoSPlan", 730, "capacity")],
        )

    def test_storage_profiles_require_exact_tier_and_redundancy(self):
        rows = resources("storage/azure-elastic-san")
        san = find(rows, "elastic_san")
        self.assertEqual(
            quantities(workloads.map_resource(san, rows)),
            [("Starter_ElasticBaseLRS", 1024, "capacity")],
        )
        san["attrs"]["sku"][0]["name"] = "Premium_ZRS"
        self.assertIsNone(workloads.map_resource(san, rows))
        rows = resources("ai-ml/ai-foundry-llm-fine-tuning")
        lake = find(rows, "storage_account")
        self.assertEqual(
            quantities(workloads.map_resource(lake, rows)), [("Starter_LakeHotLRS", 10, "example")]
        )
        lake["attrs"]["access_tier"] = "Cool"
        self.assertIsNone(workloads.map_resource(lake, rows))

    def test_premium_file_shares_use_each_regional_quota_once(self):
        rows = resources("compute/azure-virtual-desktop/bcdr")
        shares = [r for r in rows if r["type"] == "azurerm_storage_share"]
        self.assertEqual({s["region"] for s in shares}, {"eastus2", "centralus"})
        for share in shares:
            self.assertEqual(
                quantities(workloads.map_resource(share, rows)),
                [("Starter_PremiumShareLRS", 100, "capacity")],
            )
            parent = find([r for r in rows if r["region"] == share["region"]], "storage_account")
            self.assertEqual(workloads.map_resource(parent, rows), ([], []))
            self.assertIsNone(workloads.map_resource(share, [*rows, parent]))
            self.assertIsNone(workloads.map_resource(share, [share]))
            for quota in (None, -100, False):
                invalid = dict(share, attrs=dict(share["attrs"], quota=quota))
                self.assertIsNone(workloads.map_resource(invalid, rows))

    def test_cyclecloud_uses_only_the_linked_premium_share(self):
        rows = resources("hpc/cyclecloud-slurm")
        share = find(rows, "storage_share")
        account = find(rows, "storage_account")
        self.assertEqual(share["attrs"]["account_address"], account["address"])
        self.assertEqual(share["region"], "eastus2")
        self.assertEqual(
            quantities(workloads.map_resource(share, rows)),
            [("Starter_PremiumShareLRS", 100, "capacity")],
        )
        self.assertEqual(workloads.map_resource(account, rows), ([], []))
        for field, value in (("quota", 99), ("account_address", "azurerm_storage_account.other")):
            invalid = dict(share, attrs={**share["attrs"], field: value})
            self.assertIsNone(workloads.map_resource(invalid, rows))
        for tier in ("PremiumV2", "Standard"):
            account["attrs"]["account_tier"] = tier
            self.assertIsNone(workloads.map_resource(share, rows))

    def test_service_fabric_windows_node_count(self):
        rows = resources("compute/service-fabric-managed")
        cluster = find(rows, "service_fabric_managed_cluster")
        mapped, gaps = workloads.map_resource(cluster, rows)
        vm, *extras = mapped
        self.assertEqual(vm[0], "Compute_VM")
        self.assertEqual(
            vm[1],
            dict(
                OperatingSystem="Windows",
                SkuOrTier="Standard_D2s_v3",
                InstanceCount=3,
                HoursPerMonth=730,
            ),
        )
        self.assertEqual(
            quantities((extras, gaps)),
            [
                ("Starter_DiskS10LRS", 3, "capacity"),
                ("Starter_PublicIPv4", 730, "capacity"),
                ("Starter_RegionalLoadBalancer", 730, "capacity"),
            ],
        )
        self.assertIn("OS disks", " ".join(gaps))
        self.assertIn("processed GB", " ".join(gaps))
        self.assertEqual(
            [p[1:] for p in profiles.PROFILES if p[0] == "Starter_DiskS10LRS"],
            [("Storage", "Standard HDD Managed Disks", "S10 LRS", "S10 LRS Disk", "1/Month")],
        )
        node = cluster["attrs"]["node_type"][0]
        self.assertNotIn("data_disk_type", node)
        node["data_disk_type"] = "Standard_LRS"
        self.assertEqual(workloads.map_resource(cluster, rows)[0], mapped)
        node["vm_instance_count"] = -1
        self.assertIsNone(workloads.map_resource(cluster, rows))

    def test_service_fabric_rejects_unreviewed_defaults(self):
        rows = resources("compute/service-fabric-managed")
        cluster = find(rows, "service_fabric_managed_cluster")
        for section, name, value in (
            ("cluster", "region", "westus2"),
            ("cluster", "count", 2),
            ("attrs", "sku", "Standard"),
            ("attrs", "dynamic", None),
            ("node", "vm_size", "Standard_D4s_v3"),
            ("node", "primary", None),
            ("node", "stateless", True),
            ("node", "vm_instance_count", 4),
        ):
            with self.subTest(name=name):
                copy = deepcopy(cluster)
                attrs = copy["attrs"]
                targets = {"cluster": copy, "attrs": attrs, "node": attrs["node_type"][0]}
                targets[section][name] = value
                mapped, _ = workloads.map_resource(copy, rows)
                self.assertEqual([item[0] for item in mapped], ["Compute_VM"])

    def test_service_fabric_disk_and_frontend_require_independent_evidence(self):
        rows = resources("compute/service-fabric-managed")
        cluster = find(rows, "service_fabric_managed_cluster")
        disk = "Starter_DiskS10LRS"
        network = ["Starter_RegionalLoadBalancer", "Starter_PublicIPv4"]

        def extras(item, siblings):
            mapped, _ = workloads.map_resource(item, siblings)
            return [row[0] for row in mapped[1:]]

        for key, value in (
            ("data_disk_size_gb", 127),
            ("data_disk_size_gb", None),
            ("data_disk_type", "StandardSSD_LRS"),
            ("data_disk_type", None),
        ):
            with self.subTest(key=key, value=value):
                copy = deepcopy(cluster)
                copy["attrs"]["node_type"][0][key] = value
                self.assertEqual(extras(copy, rows), network)
        for kind in ("public_ip", "lb", "nat_gateway", "managed_disk"):
            with self.subTest(kind=kind):
                siblings = [*rows, {"type": "azurerm_" + kind}]
                expected = network if kind == "managed_disk" else [disk]
                self.assertEqual(extras(cluster, siblings), expected)
        cluster["attrs"]["lb_rule"] = []
        self.assertEqual(extras(cluster, rows), [disk])


class ExactSkuTests(unittest.TestCase):
    def test_daily_sql_profiles_exclude_pooled_database_children(self):
        rows = resources("database/sql-elastic-pools")
        pool = find(rows, "mssql_elasticpool")
        self.assertEqual(
            quantities(profiles.map_resource(pool, rows)),
            [("Starter_SqlPool100", 365 / 12, "capacity")],
        )
        children = [r for r in rows if r["type"] == "azurerm_mssql_database"]
        self.assertTrue(children)
        for child in children:
            self.assertIsNone(profiles.map_resource(child, rows))
        pool["attrs"]["sku"][0]["capacity"] = 200
        self.assertIsNone(profiles.map_resource(pool, rows))
        rows = resources("database/write-through-redis-sql")
        db = find(rows, "mssql_database")
        self.assertEqual(
            quantities(profiles.map_resource(db, rows)),
            [("Starter_SqlS0", 365 / 12, "capacity")],
        )
        db["attrs"]["elastic_pool_id"] = None
        self.assertIsNone(profiles.map_resource(db, rows))

    def test_disk_size_redundancy_and_count_must_match(self):
        definitions = {p[0]: p for p in profiles.PROFILES}
        for size, redundancy, sku in (
            (32, "LRS", "P4"),
            (32, "ZRS", "P4"),
            (64, "LRS", "P6"),
            (1024, "LRS", "P30"),
            (2048, "LRS", "P40"),
        ):
            with self.subTest(size=size, redundancy=redundancy):
                attrs = dict(storage_account_type="Premium_" + redundancy, disk_size_gb=size)
                disk = dict(type="azurerm_managed_disk", count=3, attrs=attrs)
                name = "Starter_Disk" + sku + redundancy
                self.assertEqual(quantities(disks.map_resource(disk, [])), [(name, 3, "capacity")])
                self.assertEqual(
                    definitions[name][3:],
                    (
                        f"{sku} {redundancy}",
                        f"{sku} {redundancy} Disk",
                        "1/Month",
                    ),
                )
                attrs["disk_size_gb"] = size + 1
                self.assertIsNone(disks.map_resource(disk, []))
                attrs.update(disk_size_gb=size, tier="P50")
                self.assertIsNone(disks.map_resource(disk, []))

    def test_linux_b2_and_premium_function_workers(self):
        rows = resources("data/azure-cache-redis")
        plan = find(rows, "service_plan")
        plan["attrs"]["worker_count"] = 2
        self.assertEqual(
            quantities(disks.map_resource(plan, rows)),
            [("Starter_AppServiceLinuxB2", 1460, "capacity")],
        )
        plan["attrs"]["os_type"] = "Windows"
        self.assertIsNone(disks.map_resource(plan, rows))
        rows = resources("compute/functions-premium-event-driven")
        premium = find(rows, "service_plan")
        self.assertEqual(
            quantities(profiles.map_resource(premium, rows)),
            [
                ("Starter_EP1Cpu", 730, "capacity"),
                ("Starter_EP1Ram", 2555, "capacity"),
            ],
        )

    def test_cache_instance_meter_bills_both_redis_nodes_once(self):
        for case, size in (
            ("database/managed-redis", "P1"),
            ("reliability/availability-zones", "P1"),
            ("data/azure-cache-redis", "C1"),
            ("industry/gaming-backend", "C1"),
        ):
            rows = resources(case)
            cache = find(rows, "redis_cache")
            with self.subTest(case=case):
                for count in (1, 2):
                    cache["count"] = count
                    self.assertEqual(
                        quantities(profiles.map_resource(cache, rows)),
                        [("Starter_Redis" + size, count * 2 * 730, "capacity")],
                    )
                for key in ("shard_count", "replicas_per_primary", "replicas_per_master"):
                    changed = dict(cache, attrs={**cache["attrs"], key: 2})
                    self.assertIsNone(profiles.map_resource(changed, rows))

    def test_different_ha_compute_units_and_redis_replication(self):
        rows = resources("database/cache-aside-redis-postgresql")
        pg = find(rows, "postgresql_flexible_server")
        # PostgreSQL uses the whole two-core SKU. MySQL uses individual vCore-hours.
        self.assertEqual(
            quantities(profiles.map_resource(pg, rows)),
            [
                ("Starter_PostgresD2ds5", 1460, "capacity"),
                ("Starter_PostgresStorage", 64, "capacity"),
            ],
        )
        pg["attrs"]["dynamic"][0]["high_availability"]["for_each"] = None
        self.assertEqual(profiles.map_resource(pg, rows)[0], [])
        redis = find(rows, "managed_redis")
        self.assertEqual(
            quantities(profiles.map_resource(redis, rows)), [("Starter_RedisB3", 1460, "capacity")]
        )
        redis["attrs"]["high_availability_enabled"] = False
        self.assertIsNone(profiles.map_resource(redis, rows))
        rows = resources("database/mysql-flexible-ha")
        mysql = find(rows, "mysql_flexible_server")
        self.assertEqual(
            quantities(profiles.map_resource(mysql, rows)),
            [("Starter_MysqlDds4", 2920, "capacity")],
        )

    def test_exact_openai_model_and_scope(self):
        rows = resources("ai-ml/ai-content-safety")
        deployment = find(rows, "cognitive_deployment")
        self.assertEqual(
            quantities(profiles.map_resource(deployment, rows)),
            [
                ("Starter_GPT4oInput", 1_000_000, "example"),
                ("Starter_GPT4oOutput", 250_000, "example"),
            ],
        )
        deployment["attrs"]["sku"][0]["name"] = "GlobalStandard"
        self.assertIsNone(profiles.map_resource(deployment, rows))
        deployment["attrs"]["sku"][0]["name"] = "Standard"
        deployment["attrs"]["model"][0]["version"] = "unknown"
        self.assertIsNone(profiles.map_resource(deployment, rows))


if __name__ == "__main__":
    unittest.main()
