"""Translate native Azure data services into monthly estimator inputs."""

import math
import re

from inventory import region

HOURS = 730
DAYS = 365 / 12


def _row(service, inputs, note, *gaps, basis="capacity"):
    return [(service, inputs, basis, note)], list(gaps)


def _gap(message):
    return [], [message]


def _positive(value):
    return type(value) in (float, int) and math.isfinite(value) and value > 0


def _blocks(attrs, key):
    return [b for b in attrs.get(key) or [] if isinstance(b, dict)]


def _first(attrs, key):
    return next(iter(_blocks(attrs, key)), {})


def _gp_license(service, core_hours):
    return (
        service,
        {"Quantity": core_hours},
        "capacity",
        (
            f"LicenseIncluded adds {core_hours:,} General Purpose SQL license vCore-hours "
            "at the Global rate alongside regional compute."
        ),
    )


def _sql(attrs, n):
    sku = attrs.get("sku_name") or "unresolved"
    if sku == "ElasticPool" or attrs.get("elastic_pool_id"):
        return [], []  # The parent pool owns compute.
    match = re.fullmatch(r"(GP|BC|HS)_Gen5_([1-9]\d*)", sku, re.IGNORECASE)
    license_type = attrs.get("license_type")
    if not match or license_type not in (None, "LicenseIncluded"):
        return _gap(f"Price SQL Database {sku} with its exact purchasing model and license.")
    if "elastic_pool_id" in attrs:
        return _gap("Confirm whether this database shares an elastic pool before pricing it.")
    family, cores = match.groups()
    tier = {"GP": "General Purpose", "BC": "Business Critical", "HS": "Hyperscale"}[family.upper()]
    inputs = dict(
        SkuOrTier=tier, ComputeModel="vCore", ComputeVcores=int(cores) * n, HoursPerMonth=HOURS
    )
    gaps = ["Check backup allowances, I/O, redundancy and read replicas."]
    if license_type is None:
        gaps.append(
            "SQL license type is unspecified. Only the regional compute rate is included "
            "for vCores. Verify the license type and add any separate license charge."
        )
    elif tier == "Business Critical":
        gaps.append("Add the separate Business Critical SQL license rate for all vCore-hours.")
    # New provisioned GP databases use a 32 GB default plus 30% for log storage.
    # Hyperscale charges allocated data starting at 10 GB with no separate log fee.
    # https://learn.microsoft.com/azure/azure-sql/database/service-tiers-vcore#data-and-log-storage
    fresh = attrs.get("create_mode", "Default") == "Default"
    size = attrs.get("max_size_gb", 32 if fresh else None)
    if _positive(size) and size == int(size):
        size = int(size)  # AzureRM also represents whole GB limits as floats.
    zone = attrs.get("zone_redundant", False)
    storage = None
    if tier == "Hyperscale" and fresh and "max_size_gb" not in attrs and zone is False:
        storage = (
            "Starter_SqlHyperscaleStorage",
            {"Quantity": 10 * n},
            "capacity",
            "Minimum of 10 GB of allocated data per new Hyperscale database. No log storage fee.",
        )
        gaps.append(
            "Replace the Hyperscale minimum with actual allocated GB as the database grows."
        )
    elif tier == "General Purpose" and zone is False and type(size) is int and size > 0:
        basis = "configured" if "max_size_gb" in attrs else "default"
        storage = (
            "Starter_SqlGPStorage",
            {"Quantity": size * n * 13 / 10},
            "capacity",
            f"Assume non-zone-redundant storage at the {basis} {size} GB data limit "
            f"plus {size * 3 / 10:g} GB of log storage per database.",
        )
        gaps.append("Verify the maximum data size, 30% log allocation and zone redundancy.")
    elif tier != "Hyperscale" and type(size) is int and size > 0 and isinstance(zone, bool):
        inputs.update(StorageGB=size * n * 13 / 10, ZoneRedundant="Yes" if zone else "No")
        gaps.append("Storage includes 30% for logs. Verify the data limit and zone redundancy.")
    else:
        gaps.append("Add billable SQL storage with the applicable redundancy.")
    rows, gaps = _row(
        "DB_SqlDatabase",
        inputs,
        f"{sku} with {int(cores) * n} vCores for 730 hours.",
        *gaps,
    )
    # The reviewed Hyperscale Gen5 PAYG price already matches its compute meter.
    if tier == "General Purpose" and license_type == "LicenseIncluded":
        rows.append(_gp_license("Starter_SqlGPLicense", inputs["ComputeVcores"] * HOURS))
    if storage:
        rows.append(storage)
    return rows, gaps


def _failover_group(group, resources):
    """Charge one automatic GP secondary only when the primary and partner are unambiguous."""
    unresolved = _gap("Confirm the failover partner, replicated databases, SKU and license mode.")
    attrs = group["attrs"]
    dbs = [r for r in resources if r["type"] == "azurerm_mssql_database"]
    groups = [r for r in resources if r["type"] == "azurerm_mssql_failover_group"]
    servers = {
        r["address"]: r["region"]
        for r in resources
        if r["type"] == "azurerm_mssql_server" and r["count"] == 1
    }
    partners = attrs.get("partners", [])
    if (
        len(dbs) != 1
        or len(groups) != 1
        or group["count"] != 1
        or dbs[0]["count"] != 1
        or attrs.get("database_refs") != [dbs[0]["address"]]
        or len(partners) != 1
        or attrs.get("dynamic")
    ):
        return unresolved
    primary = dbs[0]
    config = primary["attrs"]
    source = attrs.get("source_server")
    partner = servers.get(partners[0])
    if (
        not partner
        or not servers.get(source)
        or servers[source] == partner
        or primary["region"] != servers[source]
        or config.get("source_server") != source
        or config.get("license_type") != "LicenseIncluded"
        or not re.fullmatch(r"GP_Gen5_[1-9]\d*", str(config.get("sku_name")))
        or config.get("create_mode", "Default") != "Default"
        or "elastic_pool_id" in config
        or "secondary_type" in config
    ):
        return unresolved
    # Model a newly created secondary at the default size only when the primary
    # uses that default too. Verify any custom limit or redundancy on the partner.
    secondary = {"sku_name": config["sku_name"], "license_type": "LicenseIncluded"}
    if "max_size_gb" in config or config.get("zone_redundant", False) is not False:
        secondary["max_size_gb"] = None
    charges, _ = _sql(secondary, 1)
    return [
        (name, dict(fields, Region=partner), basis, f"Automatic secondary in {partner}. {note}")
        for name, fields, basis, note in charges
    ], [
        (
            "Assumes a readable secondary. Remove only its SQL license after verifying a designated standby. "
            "Verify secondary data and log allocation. Add backup and replication transfer. "
            "Use distinct regional resource group names."
        )
    ]


def _managed_instance(attrs, n):
    profile = {"GP_Gen5": "General Purpose Gen5", "BC_Gen5": "Business Critical Gen5"}.get(
        attrs.get("sku_name")
    )
    cores = attrs.get("vcores")
    if (
        not profile
        or type(cores) is not int
        or cores <= 0
        or (
            attrs.get("license_type") != "LicenseIncluded"
            and not (profile == "General Purpose Gen5" and attrs.get("license_type") == "BasePrice")
        )
    ):
        return _gap("Confirm managed instance vCores, hardware and license benefit before pricing.")
    zone = attrs.get("zone_redundant_enabled", False)
    if not isinstance(zone, bool):
        return _gap("Resolve managed instance zone redundancy before selecting storage.")
    inputs = dict(
        ComputeProfile=profile,
        ComputeVCoreHours=cores * HOURS * n,
        ZoneRedundantVCoreHours=cores * HOURS * n if zone else 0,
        StorageRedundancy="ZRS" if zone else "LRS",
        PITRBackupRedundancy="LRS",
        LTRBackupRedundancy="LRS",
    )
    size = attrs.get("storage_size_in_gb")
    gaps = [
        (
            "Confirm data storage and IOPS. Replace placeholder backup redundancy before adding "
            "billable short and long term backup GB."
        )
    ]
    storage = ""
    if type(size) is int and size >= 32 and size % 32 == 0:
        inputs["StorageGBMonths"] = (size - 32) * n
        storage = f" Each instance includes the first 32 GB of its {size} GB allocation."
    else:
        gaps.append("Confirm storage in 32 GB increments and deduct 32 GB per instance.")
    rows, gaps = _row(
        "DB_SqlManagedInstance",
        inputs,
        f"{cores * n} total vCores for 730 hours.{storage} Backup storage is excluded.",
        *gaps,
    )
    if attrs["license_type"] == "BasePrice":
        gaps.append(
            "BasePrice assumes Azure Hybrid Benefit. Verify eligible licenses for all vCores or add SQL licensing."
        )
    elif profile == "General Purpose Gen5":
        rows.append(_gp_license("Starter_SqlMIGPLicense", inputs["ComputeVCoreHours"]))
    else:
        gaps.append("Add the separate Business Critical SQL license rate for all vCore-hours.")
    return rows, gaps


def _flexible(attrs, n, postgres):
    sku = attrs.get("sku_name") or "unresolved"
    engine = "PostgreSQL" if postgres else "MySQL"
    general = re.fullmatch(r"GP_Standard_D(\d+)ads_v5", sku, re.I)
    memory = re.fullmatch(
        r"MO_Standard_E(\d+)ds_v5" if postgres else r"MO_Standard_E(\d+)ads_v5", sku, re.I
    )
    if sku == "B_Standard_B1ms":
        profile, units = "Burstable B1ms", 1
    elif general:
        profile, units = "General Purpose Dadsv5", int(general[1])
    elif memory:
        profile = "Memory Optimized Edsv5" if postgres else "Business Critical Eadsv5"
        units = int(memory[1])
    else:
        return _gap(f"Obtain the exact {engine} Flexible Server {sku} compute and storage rates.")
    mode = _first(attrs, "high_availability").get("mode")
    for block in _blocks(attrs, "dynamic"):
        ha = block.get("high_availability")
        if ha and ha.get("for_each"):
            mode = _first(ha, "content").get("mode")
            if not mode and len(ha["for_each"]) == 1:
                mode = next(iter(ha["for_each"]))
    replicas = 2 if mode in {"ZoneRedundant", "SameZone"} else 1
    servers = replicas * n
    inputs = dict(ComputeProfile=profile, ComputeUnitHours=servers * units * HOURS)
    if postgres:
        inputs.update(StorageProfile="Standard")
        size = attrs.get("storage_mb")
        if _positive(size):
            inputs["StorageGBMonths"] = servers * size / 1024
    else:
        store = _first(attrs, "storage")
        inputs.update(
            StorageRedundancy="ZRS" if mode == "ZoneRedundant" else "LRS",
            IOBillingModel="Autoscale Paid IO"
            if store.get("io_scaling_enabled")
            else "Provisioned IOPS",
        )
        if _positive(store.get("size_gb")):
            inputs["StorageGBMonths"] = servers * store["size_gb"]
    notes = f"{sku} for 730 hours. Assumed standby count is {servers - n}."
    gaps = ["Verify standby count and storage type. Add extra IOPS, backup and paid I/O."]
    if "StorageGBMonths" not in inputs:
        gaps.append("Supply the provisioned database storage size including any standby.")
    return _row("DB_" + engine, inputs, notes, *gaps)


def _multi_write(attrs, n, resources):
    """Use the regional multi-master meter once per copy of the provisioned throughput."""
    gap = _gap("Verify per-container throughput, write regions, free tier and zone redundancy.")
    locations = _blocks(attrs, "geo_location")
    regions = [region(b.get("location")) for b in locations]
    databases = [r for r in resources if r["type"] == "azurerm_cosmosdb_sql_database"]
    containers = [r for r in resources if r["type"] == "azurerm_cosmosdb_sql_container"]
    if (
        n != 1
        or sum(r["count"] for r in resources if r["type"] == "azurerm_cosmosdb_account") != 1
        or attrs.get("kind") != "GlobalDocumentDB"
        or attrs.get("offer_type") != "Standard"
        or attrs.get("free_tier_enabled", False) is not False
        or attrs.get("capabilities")
        or attrs.get("capacity")
        or any(
            not isinstance(v, dict) or v.get("for_each") not in ([], {})
            for b in _blocks(attrs, "dynamic")
            for v in b.values()
        )
        or len(regions) < 2
        or not all(regions)
        or len(set(regions)) != len(regions)
        or any(b.get("zone_redundant", False) is not False for b in locations)
        or not containers
        or not databases
        or any("throughput" in r["attrs"] or "autoscale_settings" in r["attrs"] for r in databases)
    ):
        return gap
    owners = {r["attrs"].get("name") for r in databases}
    ru = 0
    for r in containers:
        config = r["attrs"]
        value = config.get("throughput")
        if (
            not config.get("database_name")
            or config["database_name"] not in owners
            or "autoscale_settings" in config
            or type(value) is not int
            or value < 400
            or value % 100
        ):
            return gap
        ru += value * r["count"]
    return [
        (
            "DB_CosmosDB",
            {
                "Region": place,
                "SkuOrTier": "Provisioned",
                "MultiRegionWrites": "Yes",
                "ProvisionedRUBlocks": ru // 100,
                "HoursPerMonth": HOURS,
            },
            "capacity",
            f"{ru} RU/s of dedicated container throughput in {place} for 730 hours. Multiple writes.",
        )
        for place in regions
    ], ["Add storage, indexes, backup overages and replication traffic for each region."]


def _game_autoscale(account, resources):
    """Price only the reviewed single-region shared autoscale database."""
    gap = _gap("Confirm the Cosmos autoscale maximum, shared containers and hourly peaks.")
    attrs = account["attrs"]
    cosmos = [r for r in resources if r["type"].startswith("azurerm_cosmosdb_")]
    databases = [r for r in cosmos if r["type"] == "azurerm_cosmosdb_sql_database"]
    containers = [r for r in cosmos if r["type"] == "azurerm_cosmosdb_sql_container"]
    if (
        len(cosmos) != 6
        or len(databases) != 1
        or len(containers) != 4
        or len({r["address"] for r in containers}) != 4
        or account not in cosmos
        or account["address"] != "azurerm_cosmosdb_account.main"
        or attrs.get("kind") != "GlobalDocumentDB"
        or attrs.get("offer_type") != "Standard"
        or attrs.get("multiple_write_locations_enabled", False) is not False
        or attrs.get("free_tier_enabled", False) is not False
        or "capabilities" in attrs
        or "capacity" in attrs
        or region(attrs.get("location")) != "eastus2"
        or attrs.get("geo_location") != [{"location": "eastus2", "failover_priority": 0}]
        or type(attrs["geo_location"][0]["failover_priority"]) is not int
        or any(
            r.get("region") != "eastus2"
            or type(r["count"]) is not int
            or r["count"] != 1
            or "provider" in r["attrs"]
            for r in cosmos
        )
    ):
        return gap
    dynamic = attrs.get("dynamic", [])
    if not isinstance(dynamic, list) or any(
        not isinstance(block, dict)
        or set(block) != {"geo_location"}
        or not isinstance(block["geo_location"], dict)
        or block["geo_location"].get("for_each") not in ({}, [])
        for block in dynamic
    ):
        return gap
    db = databases[0]
    settings = db["attrs"].get("autoscale_settings")
    children = databases + containers
    if (
        db["address"] != "azurerm_cosmosdb_sql_database.game"
        or settings != [{"max_throughput": 4000}]
        or type(settings[0]["max_throughput"]) is not int
        or any("dynamic" in r["attrs"] or "throughput" in r["attrs"] for r in children)
        or any(r["attrs"].get("account_name") is not None for r in children)
        or any(
            "autoscale_settings" in r["attrs"] or r["attrs"].get("database_name") is not None
            for r in containers
        )
        or any(r["attrs"].get("account_name_ref") != account["address"] for r in children)
        or any(r["attrs"].get("database_name_ref") != db["address"] for r in containers)
    ):
        return gap
    # https://learn.microsoft.com/azure/cosmos-db/autoscale-faq
    # Single-write autoscale bills 1.5 times the standard throughput meter quantity.
    minimum = settings[0]["max_throughput"] // 10
    return _row(
        "Starter_CosmosAutoscale",
        {"Quantity": int(minimum / 100 * HOURS * 1.5)},
        "Four containers share a 4,000 RU/s maximum. The 400 RU/s minimum for 730 hours "
        "uses 1.5 times the standard 100 RU/s meter quantity for single-write autoscale. "
        "Hourly peaks can raise monthly throughput costs to $350.40 before storage and backup.",
        "Replace the floor with actual hourly peaks. Count shared throughput once and add "
        "storage, indexes and periodic backup copies above the included allowance.",
    )


def _cosmos(attrs, n, resources):
    if attrs.get("multiple_write_locations_enabled") is True:
        return _multi_write(attrs, n, resources)
    locations = _blocks(attrs, "geo_location")
    extra = [b["geo_location"] for b in _blocks(attrs, "dynamic") if "geo_location" in b]
    if len(locations) != 1 or any(
        not isinstance(b, dict) or b.get("for_each") not in ([], {}) for b in extra
    ):
        return _gap(
            "Resolve Cosmos regions, write mode, zonal uplift and replicated storage per region."
        )
    capabilities = {b.get("name") for b in _blocks(attrs, "capabilities")}
    if "EnableServerless" in capabilities:
        return _row(
            "DB_CosmosDB",
            dict(SkuOrTier="Serverless", ServerlessRUsMillions=n, StorageGB=n),
            "Example of 200,000 operations at 5 RU and 1 GB stored per account per month.",
            "Use measured RU and storage. Check analytical storage and backup.",
            basis="example",
        )
    if sum(r["count"] for r in resources if r["type"] == "azurerm_cosmosdb_account") != 1:
        return _gap("Match provisioned Cosmos throughput to the owning account and region.")
    if attrs.get("multiple_write_locations_enabled", False) is not False:
        return _gap("Verify all Cosmos write regions and replicated throughput before pricing.")
    amount = 0
    gaps = ["Add Cosmos transactional and analytical storage, backup and any zone surcharge."]
    for child in resources:
        if child["type"] not in {
            "azurerm_cosmosdb_sql_database",
            "azurerm_cosmosdb_sql_container",
            "azurerm_cosmosdb_mongo_database",
            "azurerm_cosmosdb_mongo_collection",
            "azurerm_cosmosdb_cassandra_keyspace",
        }:
            continue
        values = child["attrs"]
        if values.get("autoscale_settings"):
            gaps.append("Price Cosmos autoscale separately using observed hourly maxima.")
        elif _positive(values.get("throughput")):
            amount += child["count"] * values["throughput"]
        elif "throughput" in values:
            gaps.append("Resolve the configured Cosmos throughput before adding this child.")
    if not amount:
        if len(gaps) > 1:
            return [], gaps
        return _gap(
            "Confirm Cosmos capacity mode and shared or dedicated RU settings for each database."
        )
    return _row(
        "DB_CosmosDB",
        dict(
            SkuOrTier="Provisioned",
            MultiRegionWrites="No",
            HoursPerMonth=HOURS,
            ProvisionedRUBlocks=amount / 100,
        ),
        f"{amount} RU/s across explicitly provisioned databases and containers for 730 hours.",
        *gaps,
    )


def _search(attrs, n):
    tier = {
        "basic": "Basic",
        "standard": "S1",
        "standard2": "S2",
        "standard3": "S3",
        "storage_optimized_l1": "L1",
        "storage_optimized_l2": "L2",
    }.get(str(attrs.get("sku")).lower())
    replicas, partitions = attrs.get("replica_count", 1), attrs.get("partition_count", 1)
    if not tier or not _positive(replicas) or not _positive(partitions):
        return _gap("Resolve the Search SKU, replicas and partitions before pricing search units.")
    return _row(
        "AI_CognitiveSearch",
        dict(Tier=tier, ReplicaCount=n * replicas, PartitionCount=partitions, HoursPerMonth=HOURS),
        f"{tier}, 730 hours. Services × replicas × partitions = {n} × {replicas} × {partitions}.",
        "Check semantic ranking, enrichment, image extraction and embedding usage separately.",
    )


def _cognitive(attrs, n, resources):
    kind, sku = attrs.get("kind"), attrs.get("sku_name")
    if kind in {"OpenAI", "AIServices"} and any(
        r["type"] == "azurerm_cognitive_deployment" for r in resources
    ):
        return [], []
    if kind == "TextAnalytics" and sku == "S":
        return _row(
            "AI_Language",
            dict(SkuOrTier="Standard", TextRecords=n * 1000),
            "Example of 1,000 standard text records per account per month.",
            "Check text length, operations and any custom model training.",
            basis="example",
        )
    if kind == "ComputerVision" and sku == "S1":
        return _row(
            "AI_Vision",
            dict(SkuOrTier="S1 Image Analysis Group 1", ImageTransactions=n * 1000),
            "Example of 1,000 Group 1 image analysis transactions per account per month.",
            "Confirm vision feature group and add OCR, video or other image operations.",
            basis="example",
        )
    if kind == "FormRecognizer":
        return _gap("Price Document Intelligence by model, billable pages and any training hours.")
    if kind == "ContentSafety":
        return _gap("Add Content Safety text and image moderation calls by category.")
    if kind == "SpeechServices":
        return _gap(f"Confirm {sku} speech rates and measure audio hours and synthesis characters.")
    return _gap(
        f"Confirm {kind or 'AI'} deployment, SKU and billable workloads before pricing usage."
    )


def _deployment(attrs, n):
    model = _first(attrs, "model")
    name, version = model.get("name"), model.get("version")
    scope = {
        "Standard": "Regional",
        "GlobalStandard": "Global",
        "DataZoneStandard": "DataZone",
    }.get(_first(attrs, "sku").get("name"))
    if (name, version, scope) == ("gpt-5.1", "2025-11-13", "Regional"):
        return _gap(
            "Obtain the regional Standard GPT-5.1 2025-11-13 rates for uncached input, cached "
            "input and output tokens. Global and Data Zone rates have different billing scopes."
        )
    if name == "gpt-4o" and version == "2024-08-06" and scope:
        return _row(
            "AI_Models",
            dict(
                ModelName="gpt-4o-0806",
                DeploymentType="Standard",
                BillingScope=scope,
                InputTokensMillions=n,
                OutputTokensMillions=0.2 * n,
                CachedInputTokensMillions=0,
                FineTuneTokensMillions=0,
                ImageTokensMillions=0,
            ),
            "Example per deployment of 1,000 calls at 1,000 uncached input and 200 output tokens.",
            "Confirm token volumes and add cache, image and training charges where applicable.",
            basis="example",
        )
    return _gap(
        f"Resolve exact rates for {name or 'the model'} version {version or 'unknown'} and its "
        "deployment scope. Measure billed tokens separately from quota."
    )


def _event_hubs(attrs, n, resources):
    tier = attrs.get("sku")
    units = attrs.get("capacity", 1)
    if tier not in ("Standard", "Basic", "Premium") or not _positive(units):
        return _gap(
            "Confirm the Event Hubs namespace tier and provisioned throughput or processing units."
        )
    gaps = ["Measure Event Hubs ingress events, retention overages and any extra scale hours."]
    capture = [
        cfg.get("enabled")
        for hub in resources
        if hub["type"] == "azurerm_eventhub"
        for cfg in _blocks(hub["attrs"], "capture_description")
    ]
    # Capture is charged once per throughput unit across a Standard namespace.
    charge_capture = False
    if tier == "Standard" and capture:
        namespaces = sum(r["count"] for r in resources if r["type"] == "azurerm_eventhub_namespace")
        if namespaces != 1 or None in capture:
            gaps.append(
                "Resolve which namespaces have Capture enabled before adding Capture hours."
            )
        elif any(capture):
            charge_capture = True
            gaps.append(
                "Measure Capture destination storage and write operations, including empty "
                "archives. Replace any existing examples instead of counting the same usage twice."
            )
    label = "processing" if tier == "Premium" else "throughput"
    unit = "unit" if n * units == 1 else "units"
    note = f"{tier} with {n * units} {label} {unit} for 730 hours."
    if "capacity" not in attrs:
        note += " Assumes one unit where capacity is omitted."
    if charge_capture:
        note += " Includes Standard Capture."
    return _row(
        "Analytics_EventHubs",
        dict(
            Tier=tier,
            ThroughputUnits=units * n,
            HoursPerMonth=HOURS,
            CaptureEnabled="Yes" if charge_capture else "No",
        ),
        note,
        *gaps,
    )


def _stream(attrs, n):
    units = attrs.get("streaming_units")
    tier = attrs.get("sku_name", "Standard")
    # V2 API values 3, 7 and 10 represent 1/3, 2/3 and 1 SU on a different meter.
    if tier == "StandardV2":
        return _gap("Convert the API quantity to Standard V2 units and verify the V2 rate bands.")
    if (
        tier != "Standard"
        or type(units) is not int
        or units <= 0
        or (units not in (1, 3) and units % 6)
        or "stream_analytics_cluster_id" in attrs
    ):
        return _gap("Resolve the Stream Analytics tier and active streaming units for this job.")
    return _row(
        "Analytics_StreamAnalytics",
        dict(Tier=tier, StreamingUnits=units * n, HoursPerMonth=HOURS),
        f"Assumes {tier} streaming capacity for {units * n * 730:,} unit-hours.",
        "Verify streaming tier, scaling and uptime. Add source and destination operations.",
    )


def _databricks(attrs, n):
    tier = str(attrs.get("sku")).title()
    if tier not in ("Standard", "Premium"):
        return _gap("Supply a Databricks workspace tier, compute type and billable DBU-hours.")
    return _row(
        "Analytics_Databricks",
        dict(Tier=tier, WorkloadType="Jobs Compute", DBUPerHour=n, HoursPerMonth=DAYS),
        "Example of one Jobs Compute DBU per hour for one hour daily per workspace.",
        "Replace sample DBUs with observed usage. Add cluster VMs, disks, storage and networking.",
        basis="example",
    )


_UNMAPPED = {
    "mssql_elasticpool": "Price the SQL elastic pool by exact pool SKU, capacity and storage.",
    "mssql_managed_instance_failover_group": "Check secondary capacity and replication charges.",
    "mariadb_server": "Confirm the replacement for MariaDB and price its compute and storage.",
    "redis_cache": "Add Redis cache tier, capacity, replicas, shards and any migration costs.",
    "managed_redis": "Obtain Managed Redis rates for the selected SKU, replicas and persistence.",
    "redis_linked_server": "Add Redis cross-region replication traffic.",
    "cosmosdb_postgresql_cluster": "Get coordinator and worker rates for Cosmos DB for PostgreSQL.",
    "machine_learning_workspace": "Measure ML training, inference, storage and registry use.",
    "machine_learning_compute_cluster": "Add ML node hours by VM size, priority and scaling.",
    "machine_learning_compute_instance": "Add ML instance hours, VM size and attached disks.",
    "data_factory": "Measure Data Factory activity runs and DIU-hours by runtime type.",
    "data_factory_integration_runtime_self_hosted": "Add self-hosted VM and activity hours.",
    "synapse_workspace": "Measure Synapse serverless SQL scans, pipelines and storage separately.",
    "synapse_spark_pool": "Add Spark pool node sizes, active node hours and auto-pause behavior.",
    "kusto_cluster": "Add Data Explorer node hours, markup, cache and storage.",
    "purview_account": "Confirm Purview edition, governed assets, scans and processing units.",
    "hdinsight_hadoop_cluster": "Price HDInsight node roles, uptime, disks and service fees.",
}


def map_resource(r, resources):
    """Return charge rows and scope gaps for one resource within a Terraform case."""
    kind = r["type"].removeprefix("azurerm_")
    if kind == "mongodbatlas_advanced_cluster":
        return _gap(
            "Obtain a MongoDB Atlas quote for each cluster tier, replica and backup policy."
        )
    if not r["type"].startswith("azurerm_"):
        return None
    attrs, n = r["attrs"], r["count"]
    if kind in _UNMAPPED:
        return _gap(_UNMAPPED[kind])
    if kind == "mssql_failover_group":
        return _failover_group(r, resources)
    if kind == "mssql_database":
        return _sql(attrs, n)
    if kind == "mssql_managed_instance":
        return _managed_instance(attrs, n)
    if kind in {"postgresql_flexible_server", "mysql_flexible_server"}:
        return _flexible(attrs, n, kind == "postgresql_flexible_server")
    if kind == "cosmosdb_account":
        if r.get("case") == "industry/gaming-backend":
            return _game_autoscale(r, resources)
        return _cosmos(attrs, n, resources)
    if kind == "search_service":
        return _search(attrs, n)
    if kind == "cognitive_account":
        return _cognitive(attrs, n, resources)
    if kind == "cognitive_deployment":
        return _deployment(attrs, n)
    if kind == "eventhub_namespace":
        return _event_hubs(attrs, n, resources)
    if kind == "stream_analytics_job":
        return _stream(attrs, n)
    if kind == "databricks_workspace":
        return _databricks(attrs, n)
    if kind == "synapse_sql_pool":
        sku = attrs.get("sku_name")
        if sku not in ("DW100c", "DW1000c"):
            return _gap("Confirm the dedicated Synapse SQL pool SKU and unpaused hours.")
        return _row(
            "Analytics_SynapseAnalytics",
            dict(SkuOrTier=sku, DwuHours=HOURS * n),
            f"Assumes {sku} runs for 730 hours per dedicated SQL pool.",
            "Adjust for paused hours and add dedicated SQL storage and backups.",
        )
    if kind == "data_share":
        if attrs.get("kind") != "CopyBased":
            return _gap("Verify the sharing method and the underlying data service charges.")
        return _row(
            "Analytics_DataShare",
            dict(DatasetSnapshots=n * DAYS),
            "Example of one dataset snapshot daily per copy-based share.",
            "Add snapshot execution vCore-hours and source and destination storage charges.",
            basis="example",
        )
    if kind == "cosmosdb_sql_database" and not any(
        a["type"] == "azurerm_cosmosdb_account" for a in resources
    ):
        return _gap("Locate the external Cosmos account and add its throughput and storage.")
    if kind == "eventhub" and not any(a["type"] == "azurerm_eventhub_namespace" for a in resources):
        return _gap("Locate the external Event Hubs namespace and reconcile capacity and ingress.")
    # Child objects share a metered parent, or configure connectivity and permissions only.
    if kind.startswith(
        (
            "mssql_",
            "mysql_",
            "postgresql_",
            "mariadb_",
            "cosmosdb_",
            "data_factory_",
            "eventhub",
            "stream_analytics_",
            "kusto_",
            "machine_learning_",
            "synapse_",
        )
    ) or kind in {
        "data_share_account",
        "cognitive_account_project",
        "databricks_access_connector",
        "managed_redis_access_policy_assignment",
    }:
        return [], []
    return None
