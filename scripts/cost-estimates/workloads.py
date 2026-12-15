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


def _fabric_components(r, resources, node):
    """Incremental charges only for the reviewed Basic cluster in East US 2."""
    attrs = r["attrs"]
    if (
        r.get("case") != "compute/service-fabric-managed"
        or r.get("region") != "eastus2"
        or not positive_int(r["count"])
        or r["count"] != 1
        or attrs.get("sku") != "Basic"
        or node.get("primary") is not True
        or node.get("stateless") is not False
        or node.get("vm_size") != "Standard_D2s_v3"
        or node["vm_instance_count"] != 3
        or "dynamic" in attrs
        or "dynamic" in node
    ):
        return [], [
            "Add each boot and data disk by tier, load balancers, endpoints, IPs and outbound transfer."
        ]

    rows, gaps = [], []
    kinds = {item["type"] for item in resources}
    # https://learn.microsoft.com/azure/service-fabric/how-to-managed-cluster-networking
    rule = one(attrs.get("lb_rule"))
    if (
        attrs.get("client_connection_port") == 19000
        and attrs.get("http_gateway_port") == 19080
        and rule.get("protocol") == "tcp"
        and rule.get("frontend_port") == rule.get("backend_port") == 443
        and not {"azurerm_lb", "azurerm_public_ip", "azurerm_nat_gateway"}.intersection(kinds)
    ):
        rows.extend(
            [
                line(
                    "RegionalLoadBalancer",
                    730,
                    "One default Standard regional load balancer for 730 hours. Assume the "
                    "gateway ports, TCP 443 and any outbound rule fit the first five rules.",
                ),
                line(
                    "PublicIPv4",
                    730,
                    "One Standard static public IPv4 address on the managed cluster load "
                    "balancer for 730 hours, shared by all nodes.",
                ),
            ]
        )
        gaps.append("Verify the managed frontend and add processed GB and any rules above five.")
    else:
        gaps.append("Review load balancers, rules, processed GB and public IPs separately.")

    # AzureRM ~> 3.0. The v3.117.1 node_type schema defaults data_disk_type to Standard_LRS.
    # https://github.com/hashicorp/terraform-provider-azurerm/blob/v3.117.1/internal/services/servicefabricmanaged/service_fabric_managed_cluster_resource.go#L993-L1000
    if (
        node.get("data_disk_size_gb") == 128
        and node.get("data_disk_type", "Standard_LRS") == "Standard_LRS"
        and "azurerm_managed_disk" not in kinds
    ):
        rows.append(
            line(
                "DiskS10LRS",
                node["vm_instance_count"],
                "One 128 GiB Standard HDD LRS (S10) data disk per node for one month. "
                "Assume the AzureRM 3.x Standard_LRS default when the type is omitted.",
            )
        )
    else:
        gaps.append("Price each data disk by its deployed tier and capacity.")
    gaps.append(
        "Confirm deployed disk tiers. Add OS disks by actual size and tier, disk transactions, "
        "backup and outbound transfer separately."
    )
    return rows, gaps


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
            "Count activity, trigger and debug runs. For each copy, round billed time up to the "
            "minute before multiplying by data integration units. Add other execution time, "
            "managed VNet, self-hosted runtime, data flows and external compute separately."
        ]
    if t == "service_fabric_managed_cluster":
        node = one(a.get("node_type"))
        if (
            node.get("vm_image_publisher") == "MicrosoftWindowsServer"
            and positive_int(node.get("vm_instance_count"))
            and re.fullmatch(r"Standard_[A-Za-z0-9_]+", str(node.get("vm_size")))
        ):
            extras, gaps = _fabric_components(r, resources, node)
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
                ),
                *extras,
            ], gaps
    return None
