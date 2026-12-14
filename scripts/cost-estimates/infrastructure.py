"""Map provisioned capacity, leaving additional usage and traffic separate."""

import inventory

import compute

_IP = "Starter_PublicIPv4"
_FIREWALL = {"Standard": "Starter_FirewallStandard", "Premium": "Starter_FirewallPremium"}
_GATEWAY = "Starter_ApplicationGatewayWAFv2"
_GATEWAY_CAPACITY = "Starter_WAFv2ReservedCapacity"
_BASTION = "Starter_BastionBasic"
_ENDPOINT = "Starter_PrivateEndpoint"
_NAT = "Starter_NatGateway"
_VPN = {"VpnGw1AZ": "Starter_VpnGw1AZ", "VpnGw2AZ": "Starter_VpnGw2AZ"}

PROFILES = [
    (
        _IP,
        "Virtual Network",
        "IP Addresses",
        "Standard",
        "Standard IPv4 Static Public IP",
        "1 Hour",
    ),
    *[
        (service, "Azure Firewall", "Azure Firewall", tier, f"{tier} Deployment", "1 Hour")
        for tier, service in _FIREWALL.items()
    ],
    (
        _GATEWAY,
        "Application Gateway",
        "Application Gateway WAF v2",
        "Standard",
        "Standard Fixed Cost",
        "1/Hour",
    ),
    (
        _GATEWAY_CAPACITY,
        "Application Gateway",
        "Application Gateway WAF v2",
        "Standard",
        "Standard Capacity Units",
        "1/Hour",
    ),
    (_BASTION, "Azure Bastion", "Azure Bastion", "Basic", "Basic Gateway", "1 Hour"),
    (_NAT, "NAT Gateway", "NAT Gateway", "Standard", "Standard Gateway", "1 Hour", "Global"),
    (
        _ENDPOINT,
        "Virtual Network",
        "Virtual Network Private Link",
        "Standard",
        "Standard Private Endpoint",
        "1 Hour",
        "Global",
    ),
    *[(service, "VPN Gateway", "VPN Gateway", sku, sku, "1 Hour") for sku, service in _VPN.items()],
]


def _hours(service, count, note, gap):
    inputs = {"Quantity": 730 * count}
    basis = f"Assume {count * 730:,} total provisioned hours. {note}"
    return [(service, inputs, "capacity", basis)], [gap]


def _reserved_instances(attrs, sku):
    if "autoscale_configuration" not in attrs:
        manual = sku.get("capacity")
        return manual if type(manual) is int and 1 <= manual <= 125 else None
    blocks = attrs["autoscale_configuration"]
    if "capacity" in sku or not isinstance(blocks, list) or len(blocks) != 1:
        return None
    if not isinstance(blocks[0], dict):
        return None
    minimum = blocks[0].get("min_capacity")
    maximum = blocks[0].get("max_capacity", 10)
    if (
        type(minimum) is int
        and type(maximum) is int
        and 0 <= minimum <= 100
        and 1 <= maximum <= 125
        and minimum <= maximum
    ):
        return minimum
    return None


def _gateway(r):
    attrs, count = r["attrs"], r["count"]
    blocks = attrs.get("sku")
    if not isinstance(blocks, list) or len(blocks) != 1 or not isinstance(blocks[0], dict):
        return None
    sku = blocks[0]
    if sku.get("name") != "WAF_v2" or sku.get("tier") != "WAF_v2":
        return None
    # The fixed fee applies once per gateway, even with zero reserved instances.
    rows, gaps = _hours(
        _GATEWAY,
        count,
        "WAF v2 fixed fee at the regular rate without discounts.",
        "Verify billable capacity-unit hours, CAPTCHA sessions and bandwidth.",
    )
    minimum = _reserved_instances(attrs, sku)
    if minimum is None or r.get("region") not in ("eastus", "eastus2"):
        return rows, gaps
    if minimum:
        hours = count * minimum * 10 * 730
        rows.append(
            (
                _GATEWAY_CAPACITY,
                {"Quantity": hours},
                "capacity",
                (
                    "Gateway count × reserved instances × capacity units per instance × hours "
                    f"= {count} × {minimum} × 10 × 730 = {hours:,} capacity-unit hours."
                ),
            )
        )
    return rows, ["Add hourly capacity above the reserved minimum, CAPTCHA sessions and bandwidth."]


def _replicated_registry(r, resources):
    attrs = r["attrs"]
    replicas = attrs.get("georeplications")
    if attrs.get("sku") != "Premium" or not isinstance(replicas, list) or not replicas:
        return None
    if "dynamic" in attrs or r.get("region") not in ("eastus", "eastus2"):
        return None
    destinations = []
    for block in replicas:
        region = inventory.region(block.get("location")) if isinstance(block, dict) else None
        if region not in ("westus2", "northeurope", "westeurope") or region in destinations:
            return None
        destinations.append(region)
    rows, _ = compute.map_resource(r, resources)
    for region in destinations:
        rows.append(
            (
                "Containers_ACR",
                {
                    "Region": region,
                    "SkuOrTier": "Premium",
                    "RegistryUnitDays": 0,
                    "ReplicationUnitDays": r["count"] * compute.DAYS,
                },
                "capacity",
                f"Premium replica count of {r['count']} in {region} for a full month.",
            )
        )
    return rows, [
        "Add excess registry storage, replica storage, build tasks and cross-region transfers."
    ]


def map_resource(r, resources):
    """Match the provisioned resource once regardless of instance or connection counts."""
    kind, attrs, count = r["type"], r["attrs"], r["count"]
    if kind in ("azurerm_application_gateway", "azurerm_container_registry"):
        if type(count) is not int or count < 0:
            return [], [
                "Verify the number of active resources before pricing provisioned capacity."
            ]
        if count == 0:
            return [], []
    if kind == "azurerm_application_gateway":
        return _gateway(r)
    if kind == "azurerm_container_registry":
        return _replicated_registry(r, resources)
    if kind == "azurerm_nat_gateway":
        if type(count) is not int or count < 0:
            return None
        if count == 0:
            return [], []
        # The commercial meter is Global. US Gov has a different schedule.
        if attrs.get("sku_name") != "Standard" or r.get("region") not in (
            "eastus",
            "eastus2",
            "westus2",
            "centralus",
        ):
            return None
        return _hours(
            _NAT,
            count,
            "Standard NAT Gateway at the Global rate, charged once per gateway.",
            "Measure outbound and return GB processed. Check bandwidth and public IP costs "
            "separately, counting each address only once.",
        )
    if kind == "azurerm_public_ip":
        if (
            attrs.get("sku") != "Standard"
            or attrs.get("sku_tier", "Regional") != "Regional"
            or attrs.get("allocation_method") != "Static"
            or attrs.get("ip_version", "IPv4") != "IPv4"
            or "public_ip_prefix_id" in attrs
        ):
            return None
        return _hours(
            _IP,
            count,
            "Assume regional Standard static IPv4 where version or tier is omitted.",
            "Check bandwidth, DDoS protection and any service-specific address allowances.",
        )
    if kind == "azurerm_firewall":
        tier = attrs.get("sku_tier")
        if attrs.get("sku_name") != "AZFW_VNet" or tier not in _FIREWALL:
            return None
        return _hours(
            _FIREWALL[tier],
            count,
            f"{tier} Azure Firewall deployment in a virtual network. Fixed fee only.",
            "Add processed GB, applicable capacity-unit hours, security add-ons and bandwidth.",
        )
    if kind == "azurerm_bastion_host" and attrs.get("sku") == "Basic":
        return _hours(
            _BASTION,
            count,
            "Basic Bastion gateway hours only.",
            "Supply billable outbound transfer and check public IP charges separately.",
        )
    if kind == "azurerm_private_endpoint":
        if attrs.get("sku", "Standard") != "Standard":
            return None
        return _hours(
            _ENDPOINT,
            count,
            "Assume the Standard private endpoint hourly meter in the Global catalog.",
            "Verify the endpoint billing tier, processed GB in each direction and bandwidth.",
        )
    if kind == "azurerm_virtual_network_gateway":
        sku = attrs.get("sku")
        if attrs.get("type") != "Vpn" or sku not in _VPN:
            return None
        return _hours(
            _VPN[sku],
            count,
            f"{sku} hours per VPN gateway. Connections are separate.",
            "Add billable site-to-site tunnels, point-to-site connections and outbound transfer.",
        )
    return None
