"""Fixed networking charges for reviewed WAN topologies and regional load balancers."""

import json
import re
from collections import Counter

import hcl2
import inventory
from lark.exceptions import LarkError
from workloads import line

MASSIVE = "networking/virtual-wan/massive-scale"
DNS = "networking/virtual-wan/private-link-dns"
INTERNAL = "networking/load-balancer-internal"
SAP = "industry/sap-on-azure"
NETWEAVER = SAP + "/netweaver-windows"
BALANCERS = (INTERNAL, MASSIVE, SAP, NETWEAVER)
CIRCUITS = "azurerm_express_route_connection.circuits"
DEPLOYMENT = "azurerm_resource_group_template_deployment.region"
REGIONS = {"eastus2", "westus2"}
HOURS = 730
PROFILES = [
    *[
        ("Starter_WanExpressRoute" + label, "Virtual WAN", "Virtual WAN", unit, unit, "1 Hour")
        for label, unit in (
            ("Scale", "ExpressRoute Scale Unit"),
            ("Connection", "ExpressRoute Connection Unit"),
        )
    ],
    (
        "Starter_RegionalLoadBalancer",
        "Load Balancer",
        "Load Balancer",
        "Standard",
        "Standard Included LB Rules and Outbound Rules",
        "1 Hour",
        "Global",
    ),
    (
        "Starter_WanFirewallStandard",
        "Azure Firewall",
        "Azure Firewall",
        "Standard Secure Virtual Hub",
        "Standard Secure Virtual Hub Deployment",
        "1 Hour",
    ),
]


def _read(path):
    if path.resolve() != path or path.stat().st_size > 256_000:
        raise ValueError
    return path.read_text(encoding="utf-8-sig")


def _unique(pairs):
    if len(pairs) != len(dict(pairs)):
        raise ValueError
    return dict(pairs)


def _rules(resources, docs):
    """Resolve active rules to their exact balancer, including SAP tiers and WAN hubs."""
    balancers = {r["address"]: r for r in resources if r["type"] == "azurerm_lb"}
    counts = Counter()
    for r in resources:
        if r["type"] not in ("azurerm_lb_rule", "azurerm_lb_outbound_rule"):
            continue
        label, _, index = r["address"].partition("[")
        name = label.split(".")[1]
        (rule,) = [
            b[r["type"]][name] for b in docs[r["file"]]["resource"] if name in b.get(r["type"], {})
        ]
        match = re.fullmatch(
            r"\$\{(azurerm_lb\.\w+)(?:\[(0|each\.key|each\.value\.tier)\])?\.id\}",
            rule["loadbalancer_id"],
        )
        if not match:
            raise ValueError
        address, selector = match.groups()
        if selector == "0":
            # Counted resources have one inventory address, even for count = 1.
            if balancers[address]["attrs"].get("count") != 1:
                raise ValueError
        elif selector == "each.key":
            address += "[" + index
        elif selector == "each.value.tier":
            key = json.loads(index.removesuffix("]"))
            tier = r["attrs"]["for_each"][key]["tier"]
            if not isinstance(tier, str):
                raise ValueError
            address += "[" + json.dumps(tier) + "]"
        if address not in balancers:
            raise ValueError
        counts[address] += r["count"]
    return [
        dict(r, configured_rules=counts[r["address"]]) if r["type"] == "azurerm_lb" else r
        for r in resources
    ]


def _connections(module, main, resources, used):
    """Resolve the declared primary/backup pairs without copying any circuit IDs."""
    fixture = "tests/topology.tftest.hcl"
    (connection,) = [
        b["azurerm_express_route_connection"]["circuits"]
        for b in main["resource"]
        if "circuits" in b.get("azurerm_express_route_connection", {})
    ]
    (loop,) = [b["circuits"] for b in main["locals"] if "circuits" in b]
    (pairs,) = [b["circuit_peerings"] for b in main["variable"] if "circuit_peerings" in b]
    if (
        "default" in pairs
        or "circuit_peerings" in used
        or pairs["type"] != '${list(object({"primary": "string", "backup": "string"}))}'
        or f"{fixture}#regions" not in used
        or loop
        != (
            "${merge([for k , h in local.hubs : {for role , id in var.circuit_peerings[h.index] : "
            '"${k}-${role}" => {"hub": "${k}", "id": "${id}", '
            '"weight": "${role == "primary" ? 200 : 100}"}}])}'
        )
        or connection.get("for_each") != "${local.circuits}"
        or "count" in connection
        or connection["express_route_gateway_id"]
        != "${azurerm_express_route_gateway.hubs[each.value.hub].id}"
        or connection["express_route_circuit_peering_id"] != "${each.value.id}"
    ):
        raise ValueError
    (inputs,) = hcl2.loads(_read(module / fixture))["variables"]
    circuits = inputs["circuit_peerings"]
    if not isinstance(circuits, list) or len(circuits) != 4:
        raise ValueError
    result, seen = [], set()
    for i, pair in enumerate(circuits):
        key = f"hub{i + 1}"
        (gateway,) = [
            r for r in resources if r["address"] == f'azurerm_express_route_gateway.hubs["{key}"]'
        ]
        hub = gateway["attrs"]["for_each"][key]
        if (
            not isinstance(pair, dict)
            or set(pair) != {"primary", "backup"}
            or hub["index"] != i
            or gateway["count"] != 1
            or gateway["region"] not in REGIONS
            or inventory.region(hub["region"]) != gateway["region"]
        ):
            raise ValueError
        for role in ("primary", "backup"):
            ref = pair[role].lower()
            if ref in seen or not re.fullmatch(
                r"/subscriptions/[0-9a-f-]{36}/resourcegroups/[\w.-]+/providers/microsoft\.network/"
                r"expressroutecircuits/[\w.-]+/peerings/azureprivatepeering",
                ref,
            ):
                raise ValueError
            seen.add(ref)
            result.append(
                {
                    "case": MASSIVE,
                    "file": "main.tf",
                    "type": "azurerm_express_route_connection",
                    "address": f'{CIRCUITS}["{key}-{role}"]',
                    "count": 1,
                    "region": gateway["region"],
                    "attrs": {},
                    "reviewed_connection": True,
                }
            )
    return result, f"{fixture}#circuit_peerings"


def _dns(module, main, resources):
    """Read only the published two-region example and its linked, unconditional ARM resources."""
    (source,) = [b["topology"] for b in main["variable"] if "topology" in b]
    (deployment,) = [
        b["azurerm_resource_group_template_deployment"]["region"]
        for b in main["resource"]
        if "region" in b.get("azurerm_resource_group_template_deployment", {})
    ]
    (wan,) = [r for r in resources if r["address"] == "azurerm_virtual_wan.main"]
    if (
        "default" in source
        or wan["attrs"].get("type") != "Standard"
        or wan["count"] != 1
        or deployment.get("for_each") != "${var.topology.regions}"
        or "count" in deployment
        or deployment["template_content"] != '${file("${path.module}/../regional.json")}'
        or not deployment["parameters_content"].startswith(
            '${jsonencode({"regional": {"value": "${each.value}"}, '
            '"prefix": {"value": "${var.name}-${each.key}"}, '
            '"wanId": {"value": "${azurerm_virtual_wan.main.id}"}, '
        )
    ):
        raise ValueError
    topology = json.loads(_read(module.parent / "topology.example.json"), object_pairs_hook=_unique)
    sites = topology["regions"]
    template = json.loads(_read(module.parent / "regional.json"), object_pairs_hook=_unique)
    if (
        not isinstance(sites, dict)
        or set(sites) != {"east", "west"}
        or {inventory.region(site["location"]) for site in sites.values()} != REGIONS
        or template["$schema"]
        != "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
        or template["parameters"]["regional"]["type"] != "object"
    ):
        raise ValueError
    for kind in (
        "virtualHubs",
        "dnsResolvers/inboundEndpoints",
        "dnsResolvers/outboundEndpoints",
        "dnsForwardingRulesets",
        "azureFirewalls",
        "privateEndpoints",
    ):
        (resource,) = [r for r in template["resources"] if r["type"] == "Microsoft.Network/" + kind]
        props = resource["properties"]
        if (
            resource["location"] != "[parameters('regional').location]"
            or any(k in resource for k in ("copy", "condition", "sku", "resources"))
            or "parameters('prefix')" not in resource["name"]
            or (kind != "azureFirewalls" and "sku" in props)
        ):
            raise ValueError
        if kind == "virtualHubs" and props["virtualWan"]["id"] != "[parameters('wanId')]":
            raise ValueError
        if kind == "azureFirewalls" and (
            props["sku"] != {"name": "AZFW_Hub", "tier": "Standard"}
            or props["virtualHub"]["id"]
            != "[resourceId('Microsoft.Network/virtualHubs',concat(parameters('prefix'),'-hub'))]"
        ):
            raise ValueError
    return [
        {
            "case": DNS,
            "file": "../regional.json",
            "type": "azurerm_resource_group_template_deployment",
            "address": f'{DEPLOYMENT}["{key}"]',
            "count": 1,
            "region": inventory.region(sites[key]["location"]),
            "attrs": {},
            "reviewed_dns": True,
        }
        for key in ("east", "west")
    ], "../topology.example.json#regions"


def expand(case, folder, resources, unresolved, places, used):
    """Preserve the original review items wherever the bounded expansion is uncertain."""
    original = resources, unresolved, places, used
    if case not in (*BALANCERS, DNS):
        return original
    module = inventory.ROOT / case / "terraform"
    if (inventory.ROOT / folder) != module or module.resolve() != module:
        return original
    try:
        docs = inventory.parse(folder)
        if case in BALANCERS:
            resources = _rules(resources, docs)
            if case != MASSIVE:
                return resources, unresolved, places, used
        parent = CIRCUITS if case == MASSIVE else DEPLOYMENT
        if not any(g[0] == parent for g in unresolved) or any(
            r["address"].split("[")[0] == parent for r in resources
        ):
            return resources, unresolved, places, used
        if case == MASSIVE:
            extra, source = _connections(module, docs["main.tf"], resources, used)
        elif "topology" in used:
            return original
        else:
            extra, source = _dns(module, docs["main.tf"], resources)
    except (OSError, LarkError, ValueError, TypeError, KeyError, AttributeError, IndexError):
        return resources, unresolved, places, used
    return (
        resources + extra,
        [g for g in unresolved if g[0] != parent],
        sorted(set(places) | {r["region"] for r in extra}),
        [*used, source],
    )


def map_resource(r):
    case = r.get("case")
    if (
        case not in (*BALANCERS, DNS)
        or r.get("region") not in REGIONS
        or type(r.get("count")) is not int
        or r["count"] != 1
    ):
        return None
    kind, attrs = r["type"], r["attrs"]
    if (
        kind == "azurerm_lb"
        and case in BALANCERS
        and attrs.get("sku") == "Standard"
        and attrs.get("sku_tier", "Regional") == "Regional"
        and 1 <= r.get("configured_rules", 0) <= 5
    ):
        return [
            line(
                "RegionalLoadBalancer",
                HOURS,
                "Standard regional Load Balancer for 730 hours, including up to five rules.",
            )
        ], [
            "Check processed GB and additional load-balancing or outbound rules above five per balancer."
        ]
    if case == MASSIVE and kind == "azurerm_express_route_gateway":
        units = attrs.get("scale_units")
        if type(units) is int and 1 <= units <= 5:
            return [
                line(
                    "WanExpressRouteScale",
                    units * HOURS,
                    f"Virtual WAN ExpressRoute gateway with {units} scale units for 730 hours.",
                )
            ], [
                "Add external circuits, provider charges and network transfer. Reprice gateway units above five separately."
            ]
    if (
        case == MASSIVE
        and kind == "azurerm_express_route_connection"
        and r.get("reviewed_connection")
    ):
        return [
            line(
                "WanExpressRouteConnection",
                HOURS,
                "One active ExpressRoute private peering connection for 730 hours.",
            )
        ], [
            "Confirm the primary and backup connections at each hub against the deployed circuit inventory."
        ]
    if (
        case == DNS
        and kind == "azurerm_resource_group_template_deployment"
        and r.get("reviewed_dns")
    ):
        return [
            line("WanHub", HOURS, "One Standard Virtual WAN hub for 730 hours."),
            line(
                "WanFirewallStandard",
                HOURS,
                "One Standard Azure Firewall in a secured virtual hub for 730 hours.",
            ),
            line("DNSInbound", 1, "One Zone 1 private resolver inbound endpoint for one month."),
            line("DNSOutbound", 1, "One Zone 1 private resolver outbound endpoint for one month."),
            line("DNSRuleset", 1, "One Zone 1 DNS forwarding ruleset for one month."),
            line(
                "PrivateEndpoint",
                HOURS,
                "One Standard private endpoint for 730 hours at the Global rate.",
            ),
        ], [
            "The two-region topology.example.json supplies one deployment per region. For a single region, retain its resources and the shared DNS zone once.",
            "Add storage, logs, policy charges, firewall and endpoint processing, routed traffic and transfer.",
        ]
    return None
