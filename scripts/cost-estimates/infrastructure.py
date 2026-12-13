"""Map fixed infrastructure hours, leaving traffic and variable capacity separate."""

_IP = "Starter_PublicIPv4"
_FIREWALL = {"Standard": "Starter_FirewallStandard", "Premium": "Starter_FirewallPremium"}
_GATEWAY = "Starter_ApplicationGatewayWAFv2"
_BASTION = "Starter_BastionBasic"
_ENDPOINT = "Starter_PrivateEndpoint"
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
    (_BASTION, "Azure Bastion", "Azure Bastion", "Basic", "Basic Gateway", "1 Hour"),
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


def map_resource(r, resources):
    """Match the provisioned resource once regardless of instance or connection counts."""
    kind, attrs, count = r["type"], r["attrs"], r["count"]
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
    if kind == "azurerm_application_gateway":
        blocks = attrs.get("sku")
        if not isinstance(blocks, list) or len(blocks) != 1 or not isinstance(blocks[0], dict):
            return None
        sku = blocks[0]
        if sku.get("name") != "WAF_v2" or sku.get("tier") != "WAF_v2":
            return None
        # The fixed fee applies to the gateway, not each configured capacity unit.
        return _hours(
            _GATEWAY,
            count,
            "WAF v2 fixed fee only. Assume the regular rate without discounts.",
            "Verify billable capacity-unit hours, CAPTCHA sessions and bandwidth.",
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
