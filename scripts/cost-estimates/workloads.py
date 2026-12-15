"""Additional exact capacity selectors and explicit consumption examples."""

import math
import re

from inventory import region

PREMIUM_FILES = {"compute/azure-virtual-desktop/bcdr", "hpc/cyclecloud-slurm"}
DNS = {
    "private_dns_resolver_inbound_endpoint": ("Inbound", "Inbound Endpoint"),
    "private_dns_resolver_outbound_endpoint": ("Outbound", "Outbound Endpoint"),
    "private_dns_resolver_dns_forwarding_ruleset": ("Ruleset", "DNS Forwarding Ruleset"),
}
PROFILES = [
    *[
        (
            "Starter_DNS" + suffix,
            "Azure DNS",
            "Azure DNS",
            "Private Resolver",
            "Private Resolver " + meter,
            "1",
            "Zone 1",
        )
        for suffix, meter in DNS.values()
    ],
    (
        "Starter_ElasticBaseLRS",
        "Storage",
        "Azure Elastic SAN",
        "Premium LRS",
        "Premium LRS Provisioned Base Unit",
        "1 GiB/Month",
    ),
    (
        "Starter_LakeHotLRS",
        "Storage",
        "Azure Data Lake Storage Gen2 Hierarchical Namespace",
        "Hot LRS",
        "Hot LRS Data Stored",
        "1 GB/Month",
    ),
    (
        "Starter_PremiumShareLRS",
        "Storage",
        "Premium Files",
        "Premium LRS",
        "Premium LRS Provisioned",
        "1 GB/Month",
    ),
    ("Starter_WanHub", "Virtual WAN", "Virtual WAN", "Standard Hub", "Standard Hub Unit", "1 Hour"),
    (
        "Starter_DDoSPlan",
        "Azure DDOS Protection",
        "Azure DDOS Protection",
        "Network Protection",
        "Network Protection Plan",
        "1 Hour",
    ),
    (
        "Starter_JobCPU",
        "Azure Container Apps",
        "Azure Container Apps",
        "Standard",
        "Standard vCPU Active Usage",
        "1 Second",
    ),
    (
        "Starter_JobMemory",
        "Azure Container Apps",
        "Azure Container Apps",
        "Standard",
        "Standard Memory Active Usage",
        "1 GiB Second",
    ),
    (
        "Starter_AzureCopy",
        "Azure Data Factory v2",
        "Azure Data Factory v2",
        "Cloud",
        "Cloud Data Movement",
        "1 Hour",
    ),
    (
        "Starter_AzureActivities",
        "Azure Data Factory v2",
        "Azure Data Factory v2",
        "Cloud",
        "Cloud Orchestration Activity Run",
        "1K",
    ),
]


def one(blocks):
    return (
        blocks[0]
        if isinstance(blocks, list) and len(blocks) == 1 and isinstance(blocks[0], dict)
        else {}
    )


def positive_int(value):
    return type(value) is int and value > 0


def line(key, quantity, note, basis="capacity"):
    return ("Starter_" + key, {"Quantity": quantity}, basis, note)


def cassandra(r, resources):
    a = r["attrs"]
    children = [v for v in resources if v["type"] == "azurerm_cosmosdb_cassandra_keyspace"]
    if (
        not children
        or sum(v["count"] for v in resources if v["type"] == "azurerm_cosmosdb_account") != 1
    ):
        return None
    if (
        a.get("offer_type") != "Standard"
        or a.get("multiple_write_locations_enabled", False) is not False
        or a.get("free_tier_enabled", False) is not False
        or a.get("dynamic")
        or one(a.get("capabilities")).get("name") != "EnableCassandra"
    ):
        return None
    sites = a.get("geo_location") or []
    if not isinstance(sites, list) or any(not isinstance(s, dict) for s in sites):
        return None
    places = [region(s.get("location")) for s in sites]
    if (
        not places
        or not all(places)
        or len(set(places)) != len(places)
        or any(s.get("zone_redundant", False) is not False for s in sites)
    ):
        return None
    if any(
        not positive_int(v["attrs"].get("throughput")) or v["attrs"].get("autoscale_settings")
        for v in children
    ):
        return None
    ru = sum(v["attrs"]["throughput"] * v["count"] for v in children)
    rows = [
        (
            "DB_CosmosDB",
            dict(
                Region=place,
                SkuOrTier="Provisioned",
                MultiRegionWrites="No",
                HoursPerMonth=730,
                ProvisionedRUBlocks=ru / 100,
            ),
            "capacity",
            f"{ru} RU/s of shared keyspace throughput in {place} for 730 hours. Single write region.",
        )
        for place in places
    ]
    return rows, [
        "Add data and indexes in each region, replication transfer, any dedicated table throughput and backup overages."
    ]


def manual_job(r):
    a = r["attrs"]
    trigger = one(a.get("manual_trigger_config"))
    tmpl = one(a.get("template"))
    c = one(tmpl.get("container"))
    mem = re.fullmatch(r"(\d+(?:\.\d+)?)Gi", str(c.get("memory", "")))
    if (
        trigger.get("parallelism") != 1
        or trigger.get("replica_completion_count") != 1
        or not mem
        or not math.isfinite(float(mem[1]))
        or float(mem[1]) <= 0
        or type(c.get("cpu")) not in (int, float)
        or not math.isfinite(c["cpu"])
        or c["cpu"] <= 0
        or a.get("dynamic")
        or tmpl.get("dynamic")
        or tmpl.get("init_container")
        or a.get("workload_profile_name", "Consumption") != "Consumption"
    ):
        return None
    seconds = r["count"] * 1000 * 60
    note = "Example per job uses 1,000 successful 60-second runs per month on Consumption with no retries. Shared grants assumed exhausted."
    return [
        line("JobCPU", seconds * c["cpu"], note + f" CPU per run is {c['cpu']} vCPU.", "example"),
        line(
            "JobMemory",
            seconds * float(mem[1]),
            note + f" Memory per run is {mem[1]} GiB.",
            "example",
        ),
    ], [
        "Check the hosting plan and subscription grants. Sum active replica-seconds including retries and startup. Multiply by allocated vCPU and GiB separately.",
        "Add image pulls, logs, environment charges and any third-party runtime license.",
    ]


def map_resource(r, resources):
    t, a, n = r["type"].removeprefix("azurerm_"), r["attrs"], r["count"]
    if t == "cosmosdb_account":
        return cassandra(r, resources)
    if t == "container_app_job":
        return manual_job(r)
    if t in DNS and r["region"] in ("eastus", "eastus2", "westus2", "centralus"):
        key, desc = DNS[t]
        return [line("DNS" + key, n, f"{desc} billed for one full month in commercial Zone 1.")], [
            "Verify the DNS billing zone, allocated hours and any separate network or query charges."
        ]
    if t == "elastic_san" and one(a.get("sku")).get("name") == "Premium_LRS":
        size = a.get("base_size_in_tib")
        if positive_int(size):
            return [
                line(
                    "ElasticBaseLRS",
                    n * size * 1024,
                    f"{size} TiB of Premium LRS base capacity per SAN, converted to GiB for the full month.",
                )
            ], [
                "Price any capacity-only expansion in GiB, snapshots, private connectivity and transfers."
            ]
    if t == "virtual_hub" and (
        a.get("sku") == "Standard"
        or (
            "sku" not in a
            and [v["attrs"].get("type") for v in resources if v["type"] == "azurerm_virtual_wan"]
            == ["Standard"]
        )
    ):
        return [line("WanHub", 730 * n, "Standard Virtual WAN hub at 730 hours per hub.")], [
            "Check hub routing scale units, gateway and connection hours, appliances and monthly routed GB by path."
        ]
    if t == "network_ddos_protection_plan":
        return [
            line(
                "DDoSPlan",
                730 * n,
                "One new Network Protection plan per declaration for 730 hours. Linked VNets use the same plan.",
            )
        ], [
            "Confirm the plan will be created. For a shared existing plan, remove this plan fee and check protected public IP overages."
        ]
    if (
        t == "storage_account"
        and a.get("is_hns_enabled") is True
        and a.get("account_kind", "StorageV2") == "StorageV2"
        and a.get("account_tier") == "Standard"
        and a.get("account_replication_type") == "LRS"
        and a.get("access_tier", "Hot") == "Hot"
    ):
        return [
            line(
                "LakeHotLRS",
                n * 10,
                "Example assumes 10 GB of Hot LRS hierarchical data per account accessed through the Data Lake API.",
                "example",
            )
        ], [
            "Check the API and access tier. Measure average stored GB and add reads, writes, directory operations, SFTP time and transfer separately."
        ]
    if t == "storage_share" and r["case"] in PREMIUM_FILES:
        accounts = [
            v
            for v in resources
            if v["type"] == "azurerm_storage_account"
            and v["region"] == r["region"]
            and v["address"] == a.get("account_address")
            and v["count"] == 1
        ]
        if len(accounts) == 1 and positive_int(a.get("quota")) and a["quota"] >= 100:
            parent = accounts[0]["attrs"]
            if (
                parent.get("account_kind"),
                parent.get("account_tier"),
                parent.get("account_replication_type"),
            ) == ("FileStorage", "Premium", "LRS"):
                return [
                    line(
                        "PremiumShareLRS",
                        n * a["quota"],
                        "Premium Files LRS provisioned v1 share at its configured quota for one month.",
                    )
                ], [
                    "Verify provisioning model, burst usage, snapshots, cross-region writes and recovery test duration."
                    if r["case"] == "compute/azure-virtual-desktop/bcdr"
                    else "Verify the provisioned v1 model, snapshots, bursting and transfer."
                ]
    if (
        t == "storage_account"
        and r["case"] in PREMIUM_FILES
        and a.get("account_kind") == "FileStorage"
        and a.get("account_tier") == "Premium"
        and a.get("account_replication_type") == "LRS"
        and any(
            share["type"] == "azurerm_storage_share"
            and share["attrs"].get("account_address") == r["address"]
            for share in resources
        )
    ):
        return [], []
    if t == "data_factory" and a.get("managed_virtual_network_enabled", False) is False:
        return [
            line(
                "AzureActivities",
                1000 * n,
                "Example assumes 1,000 activity runs per factory per month on public Azure Integration Runtime.",
                "example",
            ),
            line(
                "AzureCopy",
                n * 40,
                "Example assumes 10 hours of copy activity at four data integration units per factory per month.",
                "example",
            ),
        ], [
            "Use run history to replace activity counts and billed DIU-hours. Price any managed VNet, self-hosted runtime, data flows and external compute separately."
        ]
    if t == "service_fabric_managed_cluster":
        node = one(a.get("node_type"))
        if (
            node.get("vm_image_publisher") == "MicrosoftWindowsServer"
            and positive_int(node.get("vm_instance_count"))
            and re.fullmatch(r"Standard_[A-Za-z0-9_]+", str(node.get("vm_size")))
        ):
            return [
                (
                    "Compute_VM",
                    dict(
                        OperatingSystem="Windows",
                        SkuOrTier=node["vm_size"],
                        InstanceCount=n * node["vm_instance_count"],
                        HoursPerMonth=730,
                    ),
                    "capacity",
                    "Windows Server PAYG based on the declared Service Fabric nodes for 730 hours per node.",
                )
            ], [
                "Add each boot and data disk by tier, load balancers, endpoints, IPs and outbound transfer."
            ]
    return None
