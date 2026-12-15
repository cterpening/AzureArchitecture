"""Add strict, single-meter imports locally to the estimator's normal registry."""

import json
import shutil
from pathlib import Path

import disks
import infrastructure
import narrow_charges
import wan_charges
import workloads

H = 730
PROFILES = (
    disks.PROFILES
    + infrastructure.PROFILES
    + narrow_charges.PROFILES
    + wan_charges.PROFILES
    + workloads.PROFILES
    + [
        (
            "Starter_QueuePuts",
            "Storage",
            "Queues v2",
            "Standard LRS",
            "LRS Class 1 Operations",
            "10K",
        ),
        (
            "Starter_CosmosAutoscale",
            "Azure Cosmos DB",
            "Azure Cosmos DB",
            "RUs",
            "100 RU/s",
            "1/Hour",
        ),
        (
            "Starter_TrafficMonitor",
            "Traffic Manager",
            "Traffic Manager",
            "Azure Endpoint",
            "Azure Endpoint Health Checks",
            "1",
            "Global",
        ),
        (
            "Starter_TrafficMonitorHTTPS",
            "Traffic Manager",
            "Traffic Manager",
            "Azure Endpoint",
            "Azure Endpoint HTTPS Health Check Add-On",
            "1",
            "Global",
        ),
        (
            "Starter_PgDsv3",
            "Azure Database for PostgreSQL",
            "Azure Database for PostgreSQL Flexible Server General Purpose Dsv3 Series Compute",
            "vCore",
            "vCore",
            "1 Hour",
        ),
        (
            "Starter_LoadTestVUH",
            "Azure App Testing",
            "Azure App Testing",
            "JMeter",
            "JMeter Virtual User Additional Usage",
            "1 Hour",
        ),
        (
            "Starter_PostgresStorage",
            "Azure Database for PostgreSQL",
            "Azure Database for PostgreSQL Flex Server Storage",
            "Storage",
            "Storage Data Stored",
            "1 GB/Month",
        ),
        (
            "Starter_MysqlStorage",
            "Azure Database for MySQL",
            "Azure Database for MySQL Flexible Server Storage",
            "Storage",
            "Storage Data Stored",
            "1 GB/Month",
        ),
        (
            "Starter_SqlPool100",
            "SQL Database",
            "SQL Database Elastic Pool - Standard",
            "100 DTU Pack",
            "eDTUs",
            "1/Day",
        ),
        (
            "Starter_SqlGPLicense",
            "SQL Database",
            "SQL Database Single/Elastic Pool General Purpose - SQL License",
            "vCore",
            "vCore",
            "1 Hour",
            "Global",
        ),
        (
            "Starter_SqlMIGPLicense",
            "SQL Managed Instance",
            "SQL Managed Instance General Purpose - SQL License",
            "vCore",
            "vCore",
            "1 Hour",
            "Global",
        ),
        *[
            ("Starter_" + key, "Foundry Models", "Azure OpenAI", sku, sku + " Tokens", "1K")
            for key, sku in [
                ("GPT4oInput", "gpt 4o 1120 Inp regnl"),
                ("GPT4oOutput", "gpt 4o 1120 Outp regnl"),
                ("MiniInput", "gpt-4o-mini-0718-Inp-regnl"),
                ("MiniOutput", "gpt-4o-mini-0718-Outp-regnl"),
                ("Embedding", "text-embedding-3-large-regional"),
            ]
        ],
        ("Starter_SqlBasic", "SQL Database", "SQL Database Single Basic", "B", "B DTU", "1/Day"),
        ("Starter_SqlS0", "SQL Database", "SQL Database Single Standard", "S0", "S0 DTUs", "1/Day"),
        ("Starter_SqlS1", "SQL Database", "SQL Database Single Standard", "S1", "S1 DTUs", "1/Day"),
        (
            "Starter_MysqlDds4",
            "Azure Database for MySQL",
            "Azure Database for MySQL Flexible Server General Purpose Series Compute",
            "vCore",
            "vCore",
            "1 Hour",
        ),
        (
            "Starter_PostgresD2ds5",
            "Azure Database for PostgreSQL",
            "Azure Database for PostgreSQL Flexible Server General Purpose Ddsv5 Series Compute",
            "2 vCore",
            "vCore",
            "1 Hour",
        ),
        (
            "Starter_RedisC1",
            "Redis Cache",
            "Azure Redis Cache Standard",
            "C1",
            "C1 Cache Instance",
            "1 Hour",
        ),
        (
            "Starter_RedisP1",
            "Redis Cache",
            "Azure Redis Cache Premium",
            "P1",
            "P1 Cache Instance",
            "1 Hour",
        ),
        (
            "Starter_RedisB3",
            "Redis Cache",
            "Azure Managed Redis - Balanced",
            "B3",
            "B3 Cache Instance",
            "1 Hour",
        ),
        (
            "Starter_EP1Cpu",
            "Functions",
            "Premium Functions",
            "Premium",
            "Premium vCPU Duration",
            "1 Hour",
        ),
        (
            "Starter_EP1Ram",
            "Functions",
            "Premium Functions",
            "Premium",
            "Premium Memory Duration",
            "1 GiB Hour",
        ),
    ]
)


def definitions(target):
    from azure_cost_est.paths import data_directory

    target = Path(target)
    target.mkdir(parents=True, exist_ok=True)
    for f in data_directory("service-definitions").glob("*.json"):
        shutil.copyfile(f, target / f.name)
    for key, service, product, sku, meter, unit, *place in PROFILES:
        inputs = [
            dict(name=name, required=name not in ("Notes", "Currency"), description=name)
            for name in ("ScenarioName", "Region", "Quantity", "Currency", "Notes")
        ]
        component = dict(
            name=meter,
            inputField="Quantity",
            usageUnit=(
                "operations"
                if key in ("Starter_AzureActivities", "Starter_QueuePuts")
                else "tokens"
                if unit == "1K"
                else "meter-units"
            ),
            formula="Quantity * UnitPrice",
            exactMeterName=meter,
            exactSkuName=sku,
            exactProductName=product,
            exactUnitOfMeasure=unit,
            strictMeterMatch=True,
        )
        if place:
            component["pricingRegion"] = place[0]
        data = dict(
            schemaVersion=1,
            serviceId=key,
            serviceName=product,
            workspacePath="Starter/" + key,
            columnsPath="README.md",
            samplePattern="inventory.csv",
            estimator="generic",
            pricingModel="consumption",
            retailApiServiceNames=[service],
            priceTypes=["Consumption"],
            inputs=inputs,
            components=[component],
        )
        (target / (key + ".json")).write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    return str(target)


def _traffic_monitors(profile, resources):
    """Always Serve retains basic billing while bypassing the HTTPS probes."""
    fallback = "Check DNS queries, monitored endpoints, probe protocol and interval."
    endpoints = [r for r in resources if r["type"] == "azurerm_traffic_manager_azure_endpoint"]
    plans = [r for r in resources if r["type"] == "azurerm_service_plan"]
    if endpoints and any(r["attrs"].get("sku_name") == "B1" for r in plans):
        return [], [
            (
                "B1 Web Apps cannot register as native Traffic Manager endpoints. Price S1 or higher "
                "and HTTPS monitoring for both regions, or supply the existing gateway endpoints."
            )
        ]
    locations = [r.get("region") for r in endpoints]
    if endpoints and plans and all(locations) and len(set(locations)) != len(locations):
        return [], [
            (
                "Traffic Manager allows only one native App Service endpoint per region in a profile. "
                "Choose distinct regions or price external endpoints before adding monitoring charges."
            )
        ]
    web_profile = (
        len(plans) == len(endpoints)
        and {p.get("region") for p in plans} == set(locations)
        and all(p["attrs"].get("sku_name") in ("S1", "P1v3") for p in plans)
        and sum(r["count"] for r in resources if r["type"] == profile["type"]) == 1
    )
    # The parent nested endpoint adds no health check. Only the regional
    # profile monitors the two public IPs, even if the parent routes to the edge.
    gateway_profile = (
        not plans
        and profile.get("address") == 'azurerm_traffic_manager_profile.dns["regional"]'
        and profile["count"] == 1
        and len(endpoints) == len(set(locations)) == 2
        and all(r["attrs"].get("regional_gateway") is True for r in endpoints)
    )
    probes = profile["attrs"].get("monitor_config") or []
    if (
        not endpoints
        or not all(locations)
        or any(r["count"] != 1 for r in endpoints)
        or not (web_profile or gateway_profile)
        or profile["attrs"].get("profile_status", "Enabled") != "Enabled"
        or len(probes) != 1
        or not isinstance(probes[0], dict)
        or probes[0].get("protocol") != "HTTPS"
        or probes[0].get("interval_in_seconds") != 30
        or any(
            type(r["attrs"].get(k, False)) is not bool
            for r in endpoints
            for k in ("enabled", "always_serve_enabled")
        )
    ):
        return [], [fallback]
    active = [r for r in endpoints if r["attrs"].get("enabled", True)]
    if not active:
        return [], [fallback]
    monitored = sum(not r["attrs"].get("always_serve_enabled", False) for r in active)
    return [
        (
            "Starter_TrafficMonitor" + suffix,
            {"Region": "Global", "Quantity": quantity},
            "capacity",
            f"{label} for {quantity} Azure endpoints for one month.",
        )
        for suffix, quantity, label in (
            ("", len(active), "Basic health checks"),
            ("HTTPS", monitored, "HTTPS surcharge with 30-second probes"),
        )
        if quantity
    ], ["Measure Traffic Manager DNS queries and check endpoint eligibility and monitoring status."]


def _front_door_always_serve(attrs, resources):
    # External endpoints referencing Azure services use the Azure rate.
    # https://learn.microsoft.com/azure/traffic-manager/traffic-manager-endpoint-types#external-endpoints
    # https://learn.microsoft.com/azure/traffic-manager/traffic-manager-monitoring#always-serve
    profile = attrs.get("front_door_monitor_profile")
    if (
        not profile
        or attrs.get("always_serve_enabled") is not True
        or attrs.get("enabled", True) is not True
    ):
        return False
    parents = [r for r in resources if r.get("address") == profile]
    return (
        len(parents) == 1
        and parents[0]["count"] == 1
        and parents[0]["attrs"].get("profile_status", "Enabled") == "Enabled"
        and any(
            r.get("address") == "azurerm_cdn_frontdoor_endpoint.main" and r["count"] == 1
            for r in resources
        )
    )


def _flexible_capacity(r, compute, units):
    """Pair the selected compute meter with reviewed provisioned storage only."""
    attrs, servers = r["attrs"], r["count"]
    unresolved = ([], ["Confirm high availability mode and billable standby count."])
    ha = attrs.get("high_availability", [])
    if "dynamic" in attrs:
        block = workloads.one(attrs["dynamic"]).get("high_availability")
        if "high_availability" in attrs or not isinstance(block, dict):
            return unresolved
        items = block.get("for_each")
        if not isinstance(items, list) or len(items) > 1:
            return unresolved
        ha = block.get("content") if items else []
    mode = workloads.one(ha).get("mode")
    if ha != [] and mode not in ("SameZone", "ZoneRedundant"):
        return unresolved
    copies = 2 if mode else 1
    rows = [
        (
            "Starter_" + compute,
            {"Quantity": servers * copies * units * H},
            "capacity",
            f"{attrs['sku_name']} compute. Servers × vCores per deployment = {copies} × 2.",
        )
    ]
    # https://azure.microsoft.com/pricing/details/postgresql/flexible-server/
    # https://azure.microsoft.com/pricing/details/mysql/flexible-server/
    # PostgreSQL bills the primary and the HA standby. The three reviewed MySQL
    # instances have no standby. Leave other storage tiers or unknown sizes open.
    mysql = r["type"] == "azurerm_mysql_flexible_server"
    custom_storage = {"storage_tier", "storage_type"}.intersection(attrs)
    if attrs.get("create_mode", "Default") != "Default" or custom_storage:
        storage = None
    elif mysql:
        storage = (
            "Starter_MysqlStorage"
            if r.get("region") == "eastus"
            and mode is None
            and attrs.get("storage") == [{"size_gb": 32}]
            else None
        )
    else:
        storage = (
            "Starter_PostgresStorage"
            if r.get("region") == "eastus2" and attrs.get("storage_mb") == 32768
            else None
        )
    if storage is None:
        return rows, ["Add provisioned storage, backup, throughput, replication and paid I/O."]
    rows.append(
        (
            storage,
            {"Quantity": servers * copies * 32},
            "capacity",
            "Assume 32 GiB of standard provisioned storage per server for one month. "
            + ("Includes the matching HA standby." if mode else "No standby configured."),
        )
    )
    return rows, [
        "Verify the storage tier and growth. Add backup overages, extra IOPS, throughput "
        "and replication traffic separately."
    ]


def map_resource(r, resources):
    t, a, n = r["type"].removeprefix("azurerm_"), r["attrs"], r["count"]
    sku = a.get("sku_name")

    def fixed(key, units, note, gap):
        return [("Starter_" + key, {"Quantity": n * units}, "capacity", note)], [gap]

    if t == "traffic_manager_profile":
        return _traffic_monitors(r, resources)
    if t == "traffic_manager_external_endpoint" and _front_door_always_serve(a, resources):
        return [
            (
                "Starter_TrafficMonitor",
                {"Region": "Global", "Quantity": n},
                "capacity",
                "Always Serve bills basic health checks at the Azure rate for the Front Door "
                "target without an HTTPS surcharge.",
            )
        ], ["Confirm the Azure target and measure DNS queries separately."]
    if t == "traffic_manager_nested_endpoint" and a.get("enabled") is False:
        return [], [
            "The nested endpoint is disabled by default. Confirm billing while disabled and "
            "include the separate nested endpoint fee when enabling the alternate route."
        ]

    if (
        t == "cognitive_deployment"
        and a.get("model")
        and a.get("sku")
        and a["sku"][0].get("name") == "Standard"
    ):
        model = a["model"][0]
        pin = model.get("name"), model.get("version")
        meters = {
            ("gpt-4o", "2024-11-20"): ["GPT4oInput", "GPT4oOutput"],
            ("gpt-4o-mini", "2024-07-18"): ["MiniInput", "MiniOutput"],
            ("text-embedding-3-large", "1"): ["Embedding"],
        }.get(pin, [])
        if meters and model.get("format") == "OpenAI":
            rows = []
            for key in meters:
                amount = 250000 if key.endswith("Output") else 1000000
                side = "output" if key.endswith("Output") else "uncached input"
                note = f"Example for {pin[0]} {pin[1]} at {amount:,} {side} tokens per deployment monthly."
                rows.append(("Starter_" + key, {"Quantity": n * amount}, "example", note))
            # https://learn.microsoft.com/azure/foundry/openai/concepts/model-retirement-schedule
            lifecycle = {
                "gpt-4o": "GPT-4o 2024-11-20 is legacy.",
                "gpt-4o-mini": (
                    "GPT-4o mini 2024-07-18 is deprecated. This subscription must have deployed "
                    "that version before."
                ),
                "text-embedding-3-large": (
                    "Text-embedding-3-large v1 has a scheduled retirement of February 9, 2028."
                ),
            }[pin[0]]
            if pin[0] != "text-embedding-3-large":
                lifecycle += (
                    " Active offers retire April 14, 2027. Annual figures extrapolate the current "
                    "rate and exclude migration costs."
                )
            return rows, [
                lifecycle
                + " Verify regional Standard access, actual token counts and cached usage."
            ]
    if (
        t == "mssql_elasticpool"
        and a.get("sku")
        and (a["sku"][0].get("name"), a["sku"][0].get("capacity")) == ("StandardPool", 100)
    ):
        return fixed(
            "SqlPool100",
            365 / 12,
            "One Standard 100 eDTU pack per pool per day.",
            "Verify elastic pool storage, backup and geo-replication charges.",
        )
    if t == "postgresql_flexible_server" and sku == "GP_Standard_D2s_v3":
        return _flexible_capacity(r, "PgDsv3", 2)
    if (
        t == "mssql_database"
        and sku in ("Basic", "S0", "S1")
        and "elastic_pool_id" not in a
        and "create_mode" not in a
    ):
        return fixed(
            "Sql" + sku,
            365 / 12,
            f"{sku} standalone database billed in database-days.",
            "Verify DTU tier, extra storage, replicas and backup retention.",
        )
    if t == "mysql_flexible_server" and sku == "GP_Standard_D2ds_v4":
        return _flexible_capacity(r, "MysqlDds4", 2)
    if t == "postgresql_flexible_server" and sku == "GP_Standard_D2ds_v5":
        # The meter covers the entire two-vCore SKU.
        return _flexible_capacity(r, "PostgresD2ds5", 1)
    if t == "redis_cache" and not any(
        k in a for k in ("shard_count", "replicas_per_primary", "replicas_per_master")
    ):
        size = str(a.get("family")) + str(a.get("capacity"))
        if (sku, size) in [("Standard", "C1"), ("Premium", "P1")]:
            return fixed(
                "Redis" + size,
                2 * H,
                f"One {size} cache with a primary and one replica per resource. "
                "Each node bills 730 hours on the Cache Instance meter.",
                "Verify clustering, extra replicas, migration timeline and transfer.",
            )
    if t == "managed_redis" and sku == "Balanced_B3" and a.get("high_availability_enabled") is True:
        return fixed(
            "RedisB3",
            2 * H,
            "Assume two billed B3 nodes for high availability.",
            "Confirm B3 node count, persistence, replication and bandwidth.",
        )
    if t == "service_plan" and sku in ("EP1", "WS1"):
        workers = a.get("worker_count", 1)
        if not workers:
            return [], ["Specify plan worker count and actual scaling hours."]
        hours = n * workers * H
        note = f"Assume {workers * H:,} {sku} worker-hours per plan at one vCPU and 3.5 GiB per worker."
        gap = ["Measure scale-out hours, storage, executions and connector charges."]
        if sku == "WS1":
            fields = dict(SkuOrTier="Standard", VcpuHours=hours, MemoryGBHours=hours * 3.5)
            return [("IoT_LogicApps", fields, "capacity", note)], gap
        return [
            ("Starter_EP1Cpu", {"Quantity": hours}, "capacity", note),
            ("Starter_EP1Ram", {"Quantity": hours * 3.5}, "capacity", note),
        ], gap
    return None
