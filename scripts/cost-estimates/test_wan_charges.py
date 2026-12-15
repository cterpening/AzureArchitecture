"""Offline checks for fixed WAN charges, including both regional ARM instances."""

import json
import unittest
from collections import Counter
from unittest.mock import patch

import batch
import inventory
import wan_charges as wan


def inputs(case):
    folder = case + "/terraform"
    return case, folder, *inventory.extract(case, folder, inventory.parse(folder))


def capacity(rows):
    totals = Counter()
    for resource in rows:
        for service, fields, basis, _ in batch.mapping(resource, rows)[0]:
            if basis == "capacity" and "Quantity" in fields:
                totals[service, resource["region"]] += fields["Quantity"]
    return totals


class WanTests(unittest.TestCase):
    def test_one_group_per_balancer_with_configured_rules(self):
        initial = inputs(wan.INTERNAL)
        rows, gaps, _, _ = wan.expand(*initial)
        self.assertFalse(gaps)
        self.assertEqual(capacity(rows), {("Starter_RegionalLoadBalancer", "eastus2"): 730})
        (lb,) = [r for r in rows if r["type"] == "azurerm_lb"]
        self.assertEqual(lb["configured_rules"], 1)
        self.assertNotIn(
            "configured_rules", next(r for r in initial[2] if r["type"] == "azurerm_lb")
        )
        self.assertEqual(wan.map_resource(dict(lb, configured_rules=5)), wan.map_resource(lb))
        for change in (
            {"region": None},
            {"count": 0},
            {"configured_rules": 0},
            {"configured_rules": 6},
            {"attrs": {"sku": "Basic"}},
            {"attrs": {"sku": "Standard", "sku_tier": "Global"}},
        ):
            with self.subTest(change=change):
                self.assertIsNone(wan.map_resource(dict(lb, **change)))
        # NAT rules and probes alone do not activate the first five rules charge.
        initial[2][:] = [r for r in initial[2] if r["type"] != "azurerm_lb_rule"]
        self.assertFalse(capacity(wan.expand(*initial)[0]))

    def test_sap_ha_and_listener_rules_charge_each_balancer_once(self):
        for case, expected in (
            (wan.SAP, {"azurerm_lb.hana": 1, "azurerm_lb.ascs": 1}),
            (wan.NETWEAVER, {'azurerm_lb.tier["central"]': 2, 'azurerm_lb.tier["sql"]': 1}),
        ):
            with self.subTest(case=case):
                rows, *_ = wan.expand(*inputs(case))
                self.assertEqual(
                    {
                        r["address"]: r["configured_rules"]
                        for r in rows
                        if r["type"] == "azurerm_lb"
                    },
                    expected,
                )
                self.assertEqual(capacity(rows)["Starter_RegionalLoadBalancer", "eastus2"], 1460)

    def test_sap_missing_rule_and_unresolved_tier(self):
        args = inputs(wan.SAP)
        args[2][:] = [r for r in args[2] if r["address"] != "azurerm_lb_rule.hana"]
        rows, *_ = wan.expand(*args)
        self.assertEqual(capacity(rows)["Starter_RegionalLoadBalancer", "eastus2"], 730)

        args = inputs(wan.NETWEAVER)
        rule = next(r for r in args[2] if r["type"] == "azurerm_lb_rule")
        rule["attrs"]["for_each"]["ascs"]["tier"] = None
        self.assertEqual(wan.expand(*args), args[2:])

    def test_massive_scale_primary_and_backup_connections_and_ha_rules(self):
        args = inputs(wan.MASSIVE)
        rows, gaps, places, used = wan.expand(*args)
        self.assertFalse(gaps)
        self.assertEqual(places, ["eastus2", "westus2"])
        self.assertIn("tests/topology.tftest.hcl#circuit_peerings", used)
        endpoints = [r for r in rows if r["type"] == "azurerm_express_route_connection"]
        self.assertEqual(len(endpoints), 8)
        self.assertEqual(
            {r["address"] for r in endpoints},
            {
                f'{wan.CIRCUITS}["hub{i}-{role}"]'
                for i in range(1, 5)
                for role in ("primary", "backup")
            },
        )
        self.assertNotIn("subscriptions/", json.dumps(endpoints))
        totals = capacity(rows)
        for region in places:
            self.assertEqual(totals["Starter_WanExpressRouteScale", region], 4 * 730)
            self.assertEqual(totals["Starter_WanExpressRouteConnection", region], 4 * 730)
            self.assertEqual(totals["Starter_RegionalLoadBalancer", region], 2 * 730)
            self.assertEqual(totals["Starter_WanHub", region], 2 * 730)
        gateway = next(r for r in rows if r["type"] == "azurerm_express_route_gateway")
        for value in (None, False, 0, 1.5, 6):
            self.assertIsNone(wan.map_resource(dict(gateway, attrs={"scale_units": value})))

    def test_incomplete_circuits_keep_source_gap_and_independent_capacity(self):
        args = inputs(wan.MASSIVE)
        fixture = inventory.ROOT / args[1] / "tests/topology.tftest.hcl"
        text = fixture.read_text(encoding="utf-8-sig").replace("metro-0-alternate", "metro-0-first")
        with patch.object(wan, "_read", return_value=text):
            rows, gaps, _, _ = wan.expand(*args)
        self.assertIn(wan.CIRCUITS, {g[0] for g in gaps})
        totals = capacity(rows)
        self.assertEqual(totals["Starter_WanExpressRouteConnection", "eastus2"], 0)
        self.assertEqual(totals["Starter_RegionalLoadBalancer", "eastus2"], 1460)
        self.assertEqual(totals["Starter_WanExpressRouteScale", "westus2"], 2920)

    def test_two_dns_regions_share_one_zone(self):
        rows, gaps, places, used = wan.expand(*inputs(wan.DNS))
        self.assertEqual(places, ["eastus2", "westus2"])
        self.assertIn("../topology.example.json#regions", used)
        self.assertNotIn(wan.DEPLOYMENT, {g[0] for g in gaps})
        self.assertEqual(sum(r["type"] == "azurerm_private_dns_zone" for r in rows), 1)
        self.assertEqual(sum(r["file"] == "../regional.json" for r in rows), 2)
        self.assertEqual(
            capacity(rows),
            {
                ("Starter_" + name, region): quantity
                for region in places
                for name, quantity in (
                    ("WanHub", 730),
                    ("WanFirewallStandard", 730),
                    ("PrivateEndpoint", 730),
                    ("DNSInbound", 1),
                    ("DNSOutbound", 1),
                    ("DNSRuleset", 1),
                )
            },
        )

    def test_unsupported_template_changes_retain_review_gap(self):
        args = inputs(wan.DNS)
        base = inventory.ROOT / wan.DNS
        original = wan._read
        for edit in (
            "tier",
            "copy",
            "conditional",
            "duplicate",
            "same-region",
            "missing",
            "duplicate-key",
        ):
            with self.subTest(edit=edit):
                template = json.loads(original(base / "regional.json"))
                topology = json.loads(original(base / "topology.example.json"))
                fw = next(
                    r
                    for r in template["resources"]
                    if r["type"] == "Microsoft.Network/azureFirewalls"
                )
                if edit == "tier":
                    fw["properties"]["sku"]["tier"] = "Premium"
                elif edit == "copy":
                    fw["copy"] = {"count": 2}
                elif edit == "conditional":
                    fw["condition"] = False
                elif edit == "duplicate":
                    template["resources"].append(fw)
                elif edit == "same-region":
                    topology["regions"]["west"]["location"] = "eastus2"
                elif edit == "missing":
                    del topology["regions"]["west"]
                raw = json.dumps(topology)
                if edit == "duplicate-key":
                    raw = '{"regions": {},' + raw[1:]
                with patch.object(wan, "_read", side_effect=[raw, json.dumps(template)]):
                    self.assertEqual(wan.expand(*args), args[2:])

    def test_only_reviewed_cases_and_inputs(self):
        args = inputs(wan.DNS)
        self.assertEqual(wan.expand("other", *args[1:]), args[2:])
        self.assertEqual(wan.expand(wan.DNS, "other", *args[2:]), args[2:])
        self.assertEqual(wan.expand(*args[:-1], ["topology"])[0], args[2])
        profiles = {p[0]: p for p in wan.PROFILES}
        self.assertEqual(
            profiles["Starter_RegionalLoadBalancer"][4:],
            ("Standard Included LB Rules and Outbound Rules", "1 Hour", "Global"),
        )
        self.assertEqual(
            profiles["Starter_WanFirewallStandard"][4:],
            ("Standard Secure Virtual Hub Deployment", "1 Hour"),
        )


if __name__ == "__main__":
    unittest.main()
