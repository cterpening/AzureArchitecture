"""Price declared capacity and enabled rules in otherwise lightly covered deployments."""

from compute import HOURS

SPRING_PLANS = {"B0": "Basic", "S0": "Standard"}

PROFILES = [
    (
        "Starter_SqlGPStorage",
        "SQL Database",
        "SQL Database Single/Elastic Pool General Purpose - Storage",
        "General Purpose",
        "General Purpose Data Stored",
        "1 GB/Month",
    ),
    (
        "Starter_SqlHyperscaleStorage",
        "SQL Database",
        "SQL Database Hyperscale - Storage",
        "Hyperscale",
        "Hyperscale Data Stored",
        "1 GB/Month",
    ),
    *[
        (
            f"Starter_Spring{tier}",
            "Azure Spring Cloud",
            "Azure Spring Apps",
            tier,
            f"{tier} vCPU and Memory Group Duration",
            "1 Hour",
        )
        for tier in SPRING_PLANS.values()
    ],
    (
        "Starter_AV36",
        "Specialized Compute",
        "Specialized Compute Azure VMware Solution",
        "AV36 VCF BYOL",
        "AV36 VCF BYOL Node",
        "1 Hour",
    ),
    (
        "Starter_PolicyAnalytics",
        "Azure Firewall Manager",
        "Azure Firewall Manager",
        "Policy analytics",
        "Policy analytics Deployment",
        "1 Hour",
        "Global",
    ),
    (
        "Starter_LogAlert5m",
        "Azure Monitor",
        "Azure Monitor",
        "Alerts",
        "Alerts System Log Monitored at 5 Minute Frequency",
        "1/Month",
        "Global",
    ),
]


def _one(blocks):
    if isinstance(blocks, list) and len(blocks) == 1 and isinstance(blocks[0], dict):
        return blocks[0]
    return {}


def _vm(size, nodes, note):
    inputs = {
        "SkuOrTier": size,
        "OperatingSystem": "Linux",
        "InstanceCount": nodes,
        "HoursPerMonth": HOURS,
    }
    return "Compute_VM", inputs, "capacity", f"{nodes * HOURS:,} Linux VM hours. {note}"


def _meter(service, quantity, note, gap):
    return [(service, {"Quantity": quantity}, "capacity", note)], [gap]


def _policy_analytics(attrs):
    # Accept either a literal block or a single, resolved conditional block.
    if "dynamic" not in attrs:
        return _one(attrs.get("insights")).get("enabled") is True
    if "insights" in attrs:
        return False
    block = _one(attrs["dynamic"]).get("insights")
    return (
        isinstance(block, dict)
        and isinstance(block.get("for_each"), list)
        and len(block["for_each"]) == 1
        and _one(block.get("content")).get("enabled") is True
    )


def map_resource(r, resources):
    """Leave unknown regions, SKUs, conditions and counts to the existing gap guidance."""
    if r.get("region") != "eastus2" or type(r.get("count")) is not int or r["count"] <= 0:
        return None
    kind, attrs, count = r["type"], r["attrs"], r["count"]
    if kind == "azurerm_firewall_policy" and _policy_analytics(attrs):
        return _meter(
            "Starter_PolicyAnalytics",
            HOURS * count,
            f"Policy Analytics enabled for {HOURS} hours per policy, independent of the "
            "number of attached firewalls.",
            "Confirm enabled hours, attached firewalls and policy regions. Check any separate "
            "policy fee and replace example log volume with measured ingestion.",
        )
    if "dynamic" in attrs:
        return None
    if kind == "azurerm_spring_cloud_service":
        sku = attrs.get("sku_name")
        if not isinstance(sku, str) or sku not in SPRING_PLANS:
            return None
        tier = SPRING_PLANS[sku]
        return _meter(
            f"Starter_Spring{tier}",
            HOURS * count,
            f"One {tier} base group per running service for {HOURS} hours. "
            "Assumes an eligible existing customer and no remaining shared monthly grant.",
            "Confirm eligible Spring service hours and remaining monthly grant. Add only "
            "compute and memory above the included group, plus network traffic.",
        )
    if kind == "azurerm_monitor_scheduled_query_rules_alert_v2":
        criteria = _one(attrs.get("criteria"))
        if (
            attrs.get("enabled", True) is True
            and attrs.get("evaluation_frequency") == "PT5M"
            and criteria.get("time_aggregation_method") == "Count"
            and "dimension" not in criteria
            and "dynamic" not in criteria
            and "resource_id_column" not in criteria
        ):
            return _meter(
                "Starter_LogAlert5m",
                count,
                "One monthly fee per enabled five-minute log alert rule, including its "
                "first time series. The query window does not set the billing frequency.",
                "Check additional time series, notification channels and query data charges.",
            )
    if kind == "azurerm_vmware_private_cloud" and attrs.get("sku_name") == "av36":
        hosts = _one(attrs.get("management_cluster")).get("size")
        if type(hosts) is int and 3 <= hosts <= 16:
            return _meter(
                "Starter_AV36",
                count * hosts * HOURS,
                f"{hosts} AV36 management cluster hosts per private cloud at {HOURS} hours "
                "each. The PAYG rate requires portable VMware Cloud Foundation licenses.",
                "Add separately purchased VCF licenses, additional hosts and connectivity. "
                "Confirm host availability and migration timing before AV36 retirement.",
            )
    if kind == "azurerm_kusto_cluster":
        sku = _one(attrs.get("sku"))
        if (
            sku.get("name") == "Dev(No SLA)_Standard_D11_v2"
            and type(sku.get("capacity")) is int
            and sku["capacity"] == 1
            and "optimized_auto_scale" not in attrs
        ):
            return [
                _vm(
                    "Standard_D11_v2",
                    count,
                    "One Data Explorer developer node per cluster. "
                    "The development tier has no service markup.",
                )
            ], [
                (
                    "Check actual uptime, support for this VM size, storage for retained data, "
                    "networking and load balancing."
                )
            ]
    if kind == "azurerm_redhat_openshift_cluster":
        main = _one(attrs.get("main_profile"))
        workers = _one(attrs.get("worker_profile"))
        nodes = workers.get("node_count")
        if (
            main.get("vm_size") == "Standard_D8s_v3"
            and workers.get("vm_size") == "Standard_D4s_v3"
            and type(nodes) is int
            and 3 <= nodes <= 50
        ):
            # Standard ARO attaches one Premium SSD LRS disk to each control-plane node.
            # https://learn.microsoft.com/azure/openshift/openshift-service-definitions#block-storage-rwo
            control_nodes = 3 * count
            return [
                _vm(
                    main["vm_size"],
                    control_nodes,
                    "Three OpenShift control nodes per cluster.",
                ),
                _vm(workers["vm_size"], nodes * count, "Configured OpenShift workers."),
                (
                    "Starter_DiskP30LRS",
                    {"Quantity": control_nodes},
                    "capacity",
                    "One 1,024 GiB Premium SSD LRS disk per OpenShift control node.",
                ),
            ], [
                (
                    "Add OpenShift worker licenses, worker disks, application volumes and "
                    "networking. Check ingress and actual worker hours after scaling."
                )
            ]
    return None
