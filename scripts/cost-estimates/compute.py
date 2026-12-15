"""Translate native Terraform compute capacity into AzureCostEstScripts inputs."""

from __future__ import annotations

import math
import re
from decimal import Decimal

HOURS = 730
DAYS = 365 / 12
_PLAN_SKUS = ("B1", "S1", "P1v3", "P2v3", "I1v2")
_VMS = {
    "azurerm_linux_virtual_machine": "Linux",
    "azurerm_windows_virtual_machine": "Windows",
    "azurerm_linux_virtual_machine_scale_set": "Linux",
    "azurerm_windows_virtual_machine_scale_set": "Windows",
}


def _one(blocks):
    if isinstance(blocks, list) and len(blocks) == 1 and isinstance(blocks[0], dict):
        return blocks[0]
    return {}


def _positive(value):
    if isinstance(value, bool) or value is None:
        return None
    try:
        n = float(value)
    except (TypeError, ValueError):
        return None
    return n if math.isfinite(n) and n > 0 else None


def _units(value):
    n = _positive(value)
    return int(n) if n and n.is_integer() else None


def _capacity(service, inputs, note, *gaps):
    return [(service, inputs, "capacity", note)], list(gaps)


def _vm(size, os, count, note):
    if not re.fullmatch(r"(Standard|Basic)_[A-Za-z0-9_]+", str(size)):
        return [], ["Supply the exact ARM VM size for each pool or instance."]
    if not count or os not in ("Linux", "Windows"):
        return [], ["Verify the VM operating system and provide the active instance count."]
    return _capacity(
        "Compute_VM",
        dict(SkuOrTier=size, OperatingSystem=os, InstanceCount=count, HoursPerMonth=HOURS),
        f"{os} compute for {count * HOURS:,} total instance-hours. {note}",
        "Check for missing disk, snapshot, backup, network transfer and IP charges.",
    )


def _machine(r):
    attrs = r["attrs"]
    os = _VMS[r["type"]]
    group = r["type"].endswith("_scale_set")
    image = _one(attrs.get("source_image_reference"))
    if attrs.get("priority", "Regular") != "Regular" or "license_type" in attrs:
        return [], ["Verify Spot or licensing terms separately before applying PAYG VM rates."]
    if os == "Windows" and image.get("publisher") != "MicrosoftWindowsServer":
        return [], [
            "Confirm Windows Server PAYG eligibility. Check desktop or custom image licensing."
        ]
    instances = _units(attrs.get("instances")) if group else 1
    if not instances:
        return [], ["Supply the scale set instance count and its runtime profile."]
    rows, gaps = _vm(
        attrs.get("sku" if group else "size"),
        os,
        r["count"] * instances,
        "PAYG compute only. Image and application licenses are excluded.",
    )
    if os == "Linux" and (
        image.get("publisher") not in ("Canonical", "Debian")
        or "pro" in str(image.get("offer")).lower()
    ):
        gaps.append(
            "Check the image offer and add any Linux distribution or marketplace software fees."
        )
    if group:
        gaps.append(
            "Replace configured scale set capacity with observed instance-hours after scaling."
        )
    return rows, gaps


def _pool(attrs, copies, default=False):
    label = "AKS default pool" if default else "AKS additional pool"
    if attrs.get("priority", "Regular") != "Regular":
        return [], [f"{label} needs its exact node priority and Spot rates."]
    os = attrs.get("os_type", "Linux")
    sku = str(attrs.get("os_sku", ""))
    if sku.startswith("Windows") and os != "Windows":
        return [], [f"Verify the Windows node OS and licensing for the {label}."]
    scaling = attrs.get("auto_scaling_enabled", attrs.get("enable_auto_scaling", False))
    nodes = _units(attrs.get("node_count"))
    basis = "configured"
    if not nodes and scaling and attrs.get("node_count") is None:
        nodes = _units(attrs.get("min_count"))
        basis = "minimum"
    if not nodes:
        return [], [f"Supply observed node-hours for the {label} with zero or unresolved capacity."]
    rows, gaps = _vm(
        attrs.get("vm_size"),
        os,
        copies * nodes,
        f"{label} at {basis} capacity. Nodes are separate from cluster management.",
    )
    if scaling is not False:
        gaps.append(f"Replace the {label} baseline with actual autoscaled node-hours.")
    return rows, gaps


def _standard_management(count, description):
    return (
        "Containers_AKS",
        {"SkuOrTier": "Standard", "UptimeSlaHours": count * HOURS},
        "capacity",
        f"{description} for {count * HOURS:,} cluster-hours.",
    )


def _default_egress(r):
    """Only the reviewed AKS-managed IPv4 path with a single outbound rule and IP."""
    # https://learn.microsoft.com/azure/aks/configure-load-balancer-standard
    attrs = r["attrs"]
    network = _one(attrs.get("network_profile"))
    if "network_profile" in attrs and not network:
        return False
    dynamic = attrs.get("dynamic", [])
    return (
        r.get("region") in ("eastus", "eastus2", "westus2")
        and type(r["count"]) is int
        and r["count"] > 0
        and isinstance(dynamic, list)
        and all(isinstance(block, dict) and "network_profile" not in block for block in dynamic)
        and network.get("outbound_type", "loadBalancer") == "loadBalancer"
        and network.get("load_balancer_sku", "standard") == "standard"
        and network.get("ip_versions", ["IPv4"]) == ["IPv4"]
        and not {"load_balancer_profile", "nat_gateway_profile", "dynamic"}.intersection(network)
    )


def _cluster(r):
    attrs, count = r["attrs"], r["count"]
    rows, gaps = _pool(_one(attrs.get("default_node_pool")), count, default=True)
    tier = attrs.get("sku_tier", "Free")
    if tier == "Standard":
        rows.append(_standard_management(count, "Standard AKS management"))
    elif tier == "Free":
        gaps.append("Free AKS control plane assumed. Verify the tier and any paid support.")
    else:
        gaps.append("Verify the AKS control plane tier and long-term support charges separately.")
    if _default_egress(r):
        for service, description in (
            (
                "Starter_RegionalLoadBalancer",
                "Standard regional load balancer with one outbound rule",
            ),
            ("Starter_PublicIPv4", "Standard static public IPv4 address"),
        ):
            rows.append(
                (
                    service,
                    {"Quantity": count * HOURS},
                    "capacity",
                    f"Assume one AKS-managed {description} per cluster for {HOURS} egress hours.",
                )
            )
        gaps.append(
            "Verify the default outbound load balancer and managed IP in the node resource group. "
            "Add processed GB and any extra rules above five, addresses or ingress resources."
        )
    else:
        gaps.append(
            "Check the AKS outbound route, load balancer rules, processed GB and public IPs. "
            "Include only charges outside any separately priced NAT gateway or firewall."
        )
    gaps.append("Check AKS ingress, storage volumes and monitoring usage.")
    return rows, gaps


def _registry(r):
    sku = r["attrs"].get("sku")
    if sku not in ("Basic", "Standard", "Premium"):
        return [], ["Resolve the container registry service tier."]
    return _capacity(
        "Containers_ACR",
        dict(SkuOrTier=sku, RegistryUnitDays=r["count"] * DAYS),
        f"Registry count of {r['count']} for a full month in the primary region.",
        "Add excess registry storage, build tasks, geo-replicas and data transfer.",
    )


def _containers(r):
    attrs = r["attrs"]
    tier = attrs.get("sku", "Standard")
    if attrs.get("os_type") != "Linux" or tier not in ("Standard", "Confidential"):
        return [], [
            "Resolve the container group OS and SKU. Only reviewed Linux groups are mapped."
        ]
    if attrs.get("priority", "Regular") == "Spot" and tier == "Standard":
        tier = "Standard Spot"
    elif attrs.get("priority", "Regular") != "Regular":
        return [], ["Verify the container group priority and applicable rate."]
    elif tier == "Confidential":
        tier = "Confidential containers ACI"
    cpu = memory = Decimal(0)
    for container in attrs.get("container") or []:
        cores, gb = _positive(container.get("cpu")), _positive(container.get("memory"))
        if not cores or not gb or container.get("gpu"):
            return [], ["Supply container group CPU, memory and any GPU billing dimensions."]
        cpu += Decimal(str(cores))
        memory += Decimal(str(gb))
    if not cpu or attrs.get("init_container"):
        return [], ["Verify resource requests and initialization stages for each container group."]
    if cpu < 1 or memory < 1:
        return [], ["Allocate at least 1 vCPU and 1 GB across the entire container group."]
    # Round each group's aggregate before multiplying by copies and duration.
    cores = math.ceil(cpu)
    gb = math.ceil(memory * 10) / 10
    hours = 1 if attrs.get("restart_policy") == "Never" else HOURS
    duration = hours * r["count"]
    return [
        (
            "Containers_ACI",
            dict(SkuOrTier=tier, VcpuHours=cores * duration, MemoryGBHours=gb * duration),
            "example",
            f"Example runtime of {hours * r['count']} total group-hours. "
            f"Assume rounded requests of {cores} vCPU and {gb:g} GB per group.",
        )
    ], ["Check storage and transfer. Use actual group runtime including startup and retries."]


def _service_plan(r, resources):
    attrs = r["attrs"]
    sku = next((s for s in _PLAN_SKUS if s.lower() == str(attrs.get("sku_name")).lower()), None)
    os = attrs.get("os_type")
    if not sku or os not in ("Linux", "Windows"):
        return [], [
            "Check plan SKU and OS. Price Functions, Logic Apps or unsupported tiers separately."
        ]
    # Only infer a target if there is one plan and one unambiguous autoscale profile.
    candidates = [x for x in resources if x["type"] == "azurerm_monitor_autoscale_setting"]
    targets = [x for x in resources if x["type"] == r["type"] or x["type"].endswith("_scale_set")]
    workers = attrs.get("worker_count", 1)
    basis = "configured" if "worker_count" in attrs else "assumed"
    if len(candidates) == 1 and len(targets) == 1:
        settings = candidates[0]["attrs"]
        profile = _one(settings.get("profile"))
        capacity = _one(profile.get("capacity"))
        if settings.get("enabled", True) and capacity.get("default") is not None:
            workers, basis = capacity["default"], "assumed autoscale default"
    count = _units(workers)
    if not count:
        return [], ["Supply the App Service plan worker count and running hours."]
    service = "Web_AppServiceLinux" if os == "Linux" else "Web_AppService"
    rows, gaps = _capacity(
        service,
        dict(
            SkuOrTier=sku, OperatingSystem=os, InstanceCount=count * r["count"], HoursPerMonth=HOURS
        ),
        f"Plan count × {basis} workers per plan × hours = {r['count']} × {count} × 730. Apps share capacity.",
        "Verify actual worker-hours and add applicable network transfer and storage.",
    )
    if candidates:
        gaps.append(
            "Confirm the autoscale target and replace baseline capacity with observed worker-hours."
        )
    return rows, gaps


def _static(r):
    attrs = r["attrs"]
    if attrs.get("sku_tier") != "Standard" or attrs.get("sku_size", "Standard") != "Standard":
        return [], [
            "Check Free tier limits or confirm the Static Web Apps tier and any bandwidth usage."
        ]
    return _capacity(
        "Web_StaticWebApps",
        dict(SkuOrTier="Standard App", UsageQuantity=r["count"], UsageUnit="months"),
        "One Standard app-month per deployed site.",
        "Check subscription-level bandwidth and any Static Web Apps Front Door add-on hours.",
    )


def _realtime(r):
    signalr = r["type"] == "azurerm_signalr_service"
    attrs = r["attrs"]
    block = _one(attrs.get("sku")) if signalr else attrs
    tier = {"Standard_S1": "Standard", "Premium_P1": "Premium"}.get(
        block.get("name" if signalr else "sku")
    )
    capacity = _units(block.get("capacity"))
    if not tier or not capacity:
        return [], [
            "Check Free tier limits or provide a supported real-time messaging tier and capacity."
        ]
    units = capacity * r["count"]
    return _capacity(
        "Web_SignalR" if signalr else "Web_WebPubSub",
        dict(SkuOrTier=tier, UnitDays=units * DAYS),
        f"Messaging unit count of {units} for an average month. Capacity only.",
        "Add gross messages after fan-out and payload sizing. Check transfer and scaling.",
    )


def _apim(r):
    attrs = r["attrs"]
    sku = str(attrs.get("sku_name"))
    if sku == "Consumption_0":
        return [
            (
                "Web_ApiManagement",
                dict(
                    TierFamily="Consumption",
                    Tier="Consumption",
                    MonthlyApiOperations=2_000_000 * r["count"],
                ),
                "example",
                "Example of two million operations per gateway per month before the allowance.",
            )
        ], ["Use measured operations and verify the shared allowance and network transfer."]
    match = re.fullmatch(r"(Developer|Basic|Standard|Premium|Isolated)(V2|v2)?_([1-9][0-9]*)", sku)
    if not match:
        return [], ["Verify the API Management tier and unit count."]
    name, version, quantity = match.groups()
    if version and (
        name not in ("Basic", "Standard", "Premium") or quantity != "1" or r["count"] != 1
    ):
        return [], [
            "Verify API Management v2 tier and scale-out meter identities for each deployment."
        ]
    rows, gaps = _capacity(
        "Web_ApiManagement",
        dict(
            TierFamily="V2" if version else "Classic",
            Tier=name + (" v2" if version else ""),
            Units=int(quantity) * r["count"],
            HoursPerMonth=HOURS,
        ),
        "Primary API Management capacity at 730 hours per unit.",
        "Check regional replicas, workspace and self-hosted gateways, and data transfer.",
    )
    if version:
        gaps.append("Verify monthly requests before v2 allowances and check Foundry eligibility.")
    return rows, gaps


def map_resource(r, resources):
    """Return estimated input rows and unresolved items, or None for another mapper."""
    kind = r["type"]
    if kind in _VMS:
        return _machine(r)
    if kind == "azurerm_kubernetes_cluster":
        return _cluster(r)
    if kind == "azurerm_kubernetes_fleet_manager" and _one(r["attrs"].get("hub_profile")):
        # A fleet with a hub creates its own Standard AKS cluster. The platform
        # chooses the single node's VM size, independently of member clusters.
        return [_standard_management(r["count"], "Fleet hub Standard AKS management")], [
            "Confirm the hub node VM size, disks and network charges. Count only additional "
            "member cluster capacity."
        ]
    if kind == "azurerm_kubernetes_cluster_node_pool":
        return _pool(r["attrs"], r["count"])
    if kind == "azurerm_container_registry":
        return _registry(r)
    if kind == "azurerm_container_group":
        return _containers(r)
    if kind == "azurerm_service_plan":
        return _service_plan(r, resources)
    if kind == "azurerm_static_web_app":
        return _static(r)
    if kind in ("azurerm_signalr_service", "azurerm_web_pubsub"):
        return _realtime(r)
    if kind == "azurerm_api_management":
        return _apim(r)
    if kind in (
        "azurerm_container_app",
        "azurerm_container_app_job",
        "azurerm_container_app_environment",
    ):
        return [], [
            "Check Container Apps plan, active and idle CPU and memory, requests and environment."
        ]
    if kind == "azurerm_function_app_flex_consumption":
        return [], [
            "Supply Flex Consumption executions, memory duration and always-ready instance usage."
        ]
    if kind == "azurerm_app_service_environment_v3":
        return [], [
            "Verify App Service Environment infrastructure charges separately from worker plans."
        ]
    return None
