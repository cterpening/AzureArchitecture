"""Read the reviewed two-tier ARM deployment without executing ARM or Terraform."""

import json
import re
from collections import Counter

import hcl2
import inventory
from lark.exceptions import LarkError

CASE = "reliability/availability-zones/vm-workload"
PARENT = "azurerm_resource_group_template_deployment.tiers"
FILE = "../tiers.json"
FIXTURE = "tests/workload.tftest.hcl"
LOCATION = "[parameters('profile').location]"
ZONES = "[parameters('profile').zones]"
VMSS = "Microsoft.Compute/virtualMachineScaleSets"
PUBLIC_IP = "Microsoft.Network/publicIPAddresses"
GATEWAY = "Microsoft.Network/applicationGateways"


class _ReviewNeeded(ValueError):
    """Only these explicitly worded messages can be included in a report."""


def _require(condition, message):
    if not condition:
        raise _ReviewNeeded(message)


def _read_inputs(folder, resources, used):
    parents = [r for r in resources if r["address"] == PARENT]
    _require(
        len(parents) == 1
        and parents[0]["count"] == 1
        and parents[0]["case"] == CASE
        and parents[0]["type"] == "azurerm_resource_group_template_deployment",
        "Confirm one active Terraform deployment of the VM tiers.",
    )
    _require(
        f"{FIXTURE}#profile" in used and not any(k.split("#")[-1] == "platform" for k in used),
        "Verify the workload profile and platform selection before expanding the VM tiers.",
    )
    source = inventory.ROOT / CASE
    module = source / "terraform"
    _require((inventory.ROOT / folder).resolve() == module.resolve(), "Check the VM tier folder.")
    for path in (module / FIXTURE, source / "profile.example.json", source / "tiers.json"):
        _require(path.resolve() == path, "Review the linked workload files before estimating.")
    docs = inventory.parse(folder)
    deployment = next(
        r["azurerm_resource_group_template_deployment"]["tiers"]
        for r in docs["main.tf"]["resource"]
        if "tiers" in r.get("azurerm_resource_group_template_deployment", {})
    )
    variables = {
        k: v for doc in docs.values() for b in doc.get("variable", []) for k, v in b.items()
    }
    _require(
        deployment.get("template_content") == '${file("${path.module}/../tiers.json")}'
        and deployment["parameters_content"].startswith(
            '${jsonencode({"profile": {"value": "${var.profile}"}, '
            '"platform": {"value": "${jsondecode(var.platform == null ? "{}" : '
            'jsonencode(var.platform))}"}, '
        )
        and "default" not in variables["profile"]
        and "default" in variables["platform"],
        "Verify the linked ARM file and its profile and platform parameters.",
    )
    fixture = hcl2.loads((module / FIXTURE).read_text(encoding="utf-8-sig"))
    _require(
        [v["profile"] for v in fixture["variables"] if "profile" in v]
        == ['${jsondecode(file("../profile.example.json"))}'],
        "Confirm the source of the deployment profile.",
    )
    profile = json.loads((source / "profile.example.json").read_text(encoding="utf-8-sig"))
    template = json.loads((source / "tiers.json").read_text(encoding="utf-8-sig"))
    platform = variables["platform"]["default"]
    _require(platform is None or isinstance(platform, dict), "Resolve the platform settings.")
    return template, profile, parents[0]["region"], bool(platform)


def _expand(template, profile, region, platform):
    zones = profile["zones"]
    size = profile["vmSize"]
    _require(
        region
        and inventory.region(profile["location"]) == region
        and isinstance(zones, list)
        and 2 <= len(zones) <= 3
        and all(z in ("1", "2", "3") for z in zones)
        and len(set(zones)) == len(zones)
        and isinstance(size, str)
        and re.fullmatch(r"Standard_[A-Za-z0-9_]+", size),
        "Verify the deployment region, distinct zones and VM size in the workload profile.",
    )
    _require(
        template["$schema"]
        == "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
        and all(template["parameters"][key]["type"] == "object" for key in ("profile", "platform")),
        "Review the ARM template schema and parameters.",
    )
    counts = Counter(r["type"] for r in template["resources"])
    _require(
        counts[VMSS] == 2 and counts[PUBLIC_IP] == 2 and counts[GATEWAY] == 1,
        "Review the number of scale sets, public IPs and gateways in the ARM deployment.",
    )
    rows, issues = [], []

    def add(label, kind, count=1, **attrs):
        rows.append(
            dict(
                case=CASE,
                file=FILE,
                address=f"{PARENT}.arm.{label}",
                type=f"azurerm_{kind}",
                count=count,
                region=region,
                attrs=attrs,
            )
        )

    def resource(label, kind, condition=None):
        name = f"[concat(parameters('profile').name,'-{label}')]"
        matches = [r for r in template["resources"] if r["name"] == name]
        _require(len(matches) == 1, f"Check the number of ARM resources named {label}.")
        item = matches[0]
        _require(
            item["type"] == kind
            and item["location"] == LOCATION
            and "copy" not in item
            and item.get("condition") == condition,
            f"Confirm the ARM type, location and activation rule for {label}.",
        )
        return item

    for tier in ("front", "api"):
        group = resource(tier, VMSS)
        props = group["properties"]
        vm = props["virtualMachineProfile"]
        storage = vm["storageProfile"]
        _require(
            group["zones"] == ZONES
            and group["sku"]
            == {
                "name": "[parameters('profile').vmSize]",
                "tier": "Standard",
                "capacity": "[length(parameters('profile').zones)]",
            }
            and props["orchestrationMode"] == "Flexible"
            and isinstance(vm["osProfile"]["linuxConfiguration"], dict)
            and "windowsConfiguration" not in vm["osProfile"]
            and not {"priority", "licenseType"}.intersection(vm)
            and not {"priority", "licenseType", "priorityMixPolicy"}.intersection(props)
            and storage["imageReference"]["id"] == f"[parameters('profile').{tier}Image]",
            f"Review the {tier} scale set operating system, image, capacity and license terms.",
        )
        add(tier, "linux_virtual_machine_scale_set", sku=size, instances=len(zones))
        disks = storage["dataDisks"]
        _require(len(disks) == 1, f"Check the data disk count on each {tier} VM.")
        disk = disks[0]
        gib = disk["diskSizeGB"]
        sku = disk["managedDisk"]["storageAccountType"]
        _require(
            type(gib) is int
            and gib > 0
            and disk["createOption"] == "Empty"
            and sku in ("Premium_LRS", "Premium_ZRS")
            and "copy" not in disk
            and "tier" not in disk["managedDisk"],
            f"Review disk provisioning and redundancy on each {tier} VM.",
        )
        add(
            f"{tier}.dataDisk",
            "managed_disk",
            count=len(zones),
            disk_size_gb=gib,
            storage_account_type=sku,
        )
    for label in ("gateway-ip", "egress-ip"):
        condition = "[empty(parameters('platform'))]" if label == "egress-ip" else None
        ip = resource(label, PUBLIC_IP, condition)
        if condition and platform:
            continue
        _require(
            ip["sku"] == {"name": "Standard"}
            and ip["properties"]["publicIPAllocationMethod"] == "Static"
            and ip["properties"].get("publicIPAddressVersion", "IPv4") == "IPv4",
            f"Check the address version, SKU and allocation method for {label}.",
        )
        add(label, "public_ip", sku="Standard", allocation_method="Static")
    gateway = resource("gateway", GATEWAY)["properties"]
    sku = gateway["sku"]
    _require(
        isinstance(sku, dict)
        and sku.get("name") == sku.get("tier") == "WAF_v2"
        and set(sku) <= {"name", "tier", "capacity"},
        "Review the application gateway SKU and scaling settings.",
    )
    # Preserve the fixed fee when a scaling expression cannot be read literally.
    attrs = {"sku": [sku]}
    if "autoscaleConfiguration" in gateway:
        scale = gateway["autoscaleConfiguration"]
        names = {"minCapacity": "min_capacity", "maxCapacity": "max_capacity"}
        settings = (
            {names[k]: v for k, v in scale.items() if k in names} if isinstance(scale, dict) else {}
        )
        attrs["autoscale_configuration"] = [settings]
    add("gateway", "application_gateway", **attrs)
    issues.append(
        (
            PARENT,
            FILE,
            "Confirm gallery image licensing, OS disk sizes, snapshots and backups. "
            "Replace the initial VM count with actual scale history.",
        )
    )
    route = "platform peering and firewall" if platform else "NAT gateway"
    issues.append(
        (
            PARENT,
            FILE,
            (
                f"Add {route} and internal load balancer charges, processed traffic and "
                "any extra WAF capacity. Review remaining ARM resources separately."
            ),
        )
    )
    return rows, issues


def expand(case, folder, resources, used):
    """Return all supported rows together or a review issue if the template has changed."""
    if case != CASE:
        return [], []
    try:
        return _expand(*_read_inputs(folder, resources, used))
    except (
        OSError,
        LarkError,
        ValueError,
        TypeError,
        KeyError,
        AttributeError,
        StopIteration,
    ) as exc:
        reason = (
            str(exc)
            if isinstance(exc, _ReviewNeeded)
            else "Verify the linked ARM file and profile."
        )
        return [], [(PARENT, "main.tf", reason)]
