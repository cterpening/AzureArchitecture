"""Bounded static expansion for the reviewed Terraform network topologies."""

import json
import unittest
from collections import Counter
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import batch
import inventory

DEPARTMENTS = "networking/virtual-wan/department-routing"
DUAL_STACK = "networking/ipv6-dual-stack"
EDGES = "networking/azure-route-server/routed-appliances"
DNS_HUB = "networking/private-endpoint-hub"
INGRESS = "networking/front-door-private-link/mission-critical-http/global"


def project(case, files=None):
    folder = case + "/terraform"
    return inventory.extract(case, folder, files or inventory.parse(folder))


def of_type(rows, kind):
    return [r for r in rows if r["type"] == "azurerm_" + kind]


class NetworkIterationTests(unittest.TestCase):
    def test_aks_edge_workspace_inherits_the_private_link_test_region(self):
        rows, gaps, places, used = project("networking/front-door-private-link/aks-gateway/edge")
        self.assertFalse(gaps)
        self.assertEqual(places, ["eastus2"])
        self.assertEqual(used, ["tests/edge.tftest.hcl#private_link_region"])
        (workspace,) = of_type(rows, "log_analytics_workspace")
        self.assertEqual(workspace["region"], "eastus2")
        (charge,) = batch.mapping(workspace, rows)[0]
        self.assertEqual(
            (charge[0], charge[1]["IngestedGB"], charge[2]), ("Mgmt_LogAnalytics", 10, "example")
        )

    def test_literal_private_zones_are_charged_once_per_zone(self):
        rows, gaps, _, _ = project(DNS_HUB)
        self.assertFalse(gaps)
        zones = of_type(rows, "private_dns_zone")
        links = of_type(rows, "private_dns_zone_virtual_network_link")
        self.assertEqual(len(links), 12)  # Hub only, no spoke IDs by default.
        self.assertEqual(len({r["attrs"]["name"] for r in zones}), 12)
        charges = [item for r in zones + links for item in batch.mapping(r, rows)[0]]
        self.assertEqual(len(charges), 24)
        self.assertEqual(sum(fields["PrivateZoneCount"] for _, fields, _, _ in charges), 12)
        self.assertEqual(sum(fields["MonthlyQueries"] for _, fields, _, _ in charges), 1_200_000)

    def test_unquoted_or_interpolated_dns_names_leave_the_whole_set_unresolved(self):
        for item in ("var.zone", "local.other", '"${var.domain}"', '"zone.${var.suffix}"'):
            source = 'locals { private_dns_zones = toset(["one.example", ' + item + "]) }"
            with self.subTest(item=item):
                self.assertIs(inventory._literal_dns_zones(source), inventory.UNKNOWN)
        source = 'locals { private_dns_zones = toset(["a.test", "a.test",]) }'
        self.assertEqual(inventory._literal_dns_zones(source), {"a.test": "a.test"})

    def test_only_regional_profile_monitors_gateway_public_ips(self):
        rows, gaps, regions, used = project(INGRESS)
        self.assertFalse(gaps)
        self.assertEqual(regions, ["eastus2", "westus2"])
        self.assertEqual(used, ["tests/ingress.tftest.hcl#stamps"])
        (workspace,) = of_type(rows, "log_analytics_workspace")
        self.assertEqual(workspace["region"], "eastus2")
        profiles = {r["address"]: r for r in of_type(rows, "traffic_manager_profile")}
        child = profiles['azurerm_traffic_manager_profile.dns["regional"]']
        parent = profiles['azurerm_traffic_manager_profile.dns["global"]']
        self.assertFalse(batch.mapping(parent, rows)[0])
        charges = batch.mapping(child, rows)[0]
        self.assertEqual(
            [(service, fields["Region"], fields["Quantity"]) for service, fields, _, _ in charges],
            [("Starter_TrafficMonitor", "Global", 2), ("Starter_TrafficMonitorHTTPS", "Global", 2)],
        )
        first, second = of_type(rows, "traffic_manager_azure_endpoint")
        self.assertEqual({first["region"], second["region"]}, set(regions))
        self.assertIsNone(first["attrs"]["target_resource_id"])
        first["attrs"]["enabled"] = False
        self.assertEqual([item[1]["Quantity"] for item in batch.mapping(child, rows)[0]], [1, 1])
        del second["attrs"]["regional_gateway"]
        self.assertFalse(batch.mapping(child, rows)[0])

    def test_stamp_input_requires_distinct_azure_ips_and_regions(self):
        prefix = (
            "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/"
            "providers/Microsoft.Network/publicIPAddresses/"
        )
        stamps = {
            "primary": {"region": "eastus2", "gateway_public_ip_id": prefix + "east"},
            "secondary": {"region": "westus2", "gateway_public_ip_id": prefix + "west"},
        }
        self.assertEqual(
            inventory._example_input("stamps", stamps),
            {"primary": {"region": "eastus2"}, "secondary": {"region": "westus2"}},
        )
        for change in (
            {"gateway_public_ip_id": prefix + "EAST"},
            {"gateway_public_ip_id": "${var.target}"},
            {"region": "East US 2"},
            {"region": None},
        ):
            sample = {**stamps, "secondary": {**stamps["secondary"], **change}}
            self.assertIs(inventory._example_input("stamps", sample), inventory.UNKNOWN)

    def test_departments_use_distinct_appliances_and_bidirectional_spokes(self):
        rows, gaps, regions, used = project(DEPARTMENTS)
        self.assertFalse(gaps)
        self.assertEqual(regions, ["eastus2"])
        self.assertEqual(used, ["../topology.json#networks"])
        self.assertEqual(len(of_type(rows, "virtual_network")), 6)
        self.assertEqual(len(of_type(rows, "virtual_network_peering")), 8)
        self.assertEqual(len(of_type(rows, "virtual_hub_connection")), 4)
        self.assertFalse(of_type(rows, "express_route_gateway"))
        for kind in ("linux_virtual_machine", "public_ip", "nat_gateway"):
            resources = of_type(rows, kind)
            self.assertEqual(len(resources), 2)
            self.assertEqual(
                {r["address"].split("[")[-1] for r in resources}, {'"otTransit"]', '"itTransit"]'}
            )
            self.assertEqual({r["region"] for r in resources}, {"eastus2"})
        for vm in of_type(rows, "linux_virtual_machine"):
            self.assertEqual(vm["attrs"]["size"], "Standard_D2s_v5")
        for nic in of_type(rows, "network_interface"):
            self.assertIsNone(nic["attrs"]["ip_configuration"][0]["private_ip_address"])

    def test_malformed_duplicate_or_oversized_topology_remains_unresolved(self):
        with TemporaryDirectory() as tmp, patch.object(inventory, "ROOT", Path(tmp)):
            folder = DEPARTMENTS + "/terraform"
            (Path(tmp) / folder).mkdir(parents=True)
            path = Path(tmp) / DEPARTMENTS / "topology.json"
            for data in (
                "{}",
                '{"networks":{"itA":{"department":"it"},"itA":{"department":"ot"}}}',
                '{"networks":{"itA":{"department":"it","appliance":null}}}',
                json.dumps({"networks": {"n" + str(i): {"department": "it"} for i in range(1025)}}),
                "x" * 1_000_001,
            ):
                path.write_text(data, encoding="utf-8")
                self.assertIs(inventory._read_department_networks(folder), inventory.UNKNOWN)

    def test_new_file_or_filter_cannot_trigger_default_appliances(self):
        files = inventory.parse(DEPARTMENTS + "/terraform")
        local = files["main.tf"]["locals"][0]
        original = local["topology"]
        local["topology"] = original.replace("topology.json", "another.json")
        with patch.object(inventory, "_read_department_networks", side_effect=AssertionError()):
            rows, gaps, _, _ = project(DEPARTMENTS, files)
        self.assertFalse(of_type(rows, "linux_virtual_machine"))
        self.assertIn("azurerm_nat_gateway.outbound", {g[0] for g in gaps})
        local["topology"] = original
        local["appliances"] = local["appliances"].replace("can(n.appliance)", "var.unreviewed")
        rows, gaps, _, _ = project(DEPARTMENTS, files)
        self.assertFalse(of_type(rows, "linux_virtual_machine"))
        self.assertIn("azurerm_public_ip.outbound", {g[0] for g in gaps})

    def test_default_dual_stack_peers_and_optional_probes(self):
        files = inventory.parse(DUAL_STACK + "/terraform")
        config = next(
            b["probe_ssh_public_key"]
            for b in files["variables.tf"]["variable"]
            if "probe_ssh_public_key" in b
        )
        self.assertEqual(config["default"], "")
        for value, probes, unresolved in (("", 0, False), ("example", 2, False), (None, 0, True)):
            with self.subTest(probe_count=probes, unresolved=unresolved):
                config["default"] = value
                rows, gaps, _, _ = project(DUAL_STACK, files)
                self.assertEqual(len(of_type(rows, "virtual_network")), 2)
                self.assertEqual(len(of_type(rows, "virtual_network_peering")), 2)
                self.assertEqual(len(of_type(rows, "linux_virtual_machine")), probes)
                self.assertEqual(
                    "azurerm_linux_virtual_machine.probe" in {g[0] for g in gaps}, unresolved
                )

    def test_existing_underlay_ids_are_never_billed_or_copied(self):
        rows, _, _, _ = project(EDGES)
        self.assertEqual(Counter(r["region"] for r in of_type(rows, "public_ip")), {"eastus2": 2})
        source = {"nodes": {"first": {}, "second": {"underlayIpId": "existing-id"}}}
        expr = "{for name , node in var.region.nodes : name => node if node.underlayIpId == null}"
        for supported in (False, True):
            value = inventory._example_input("region", source, optional_underlay=supported)
            self.assertNotIn("existing-id", json.dumps(value))
            selected = inventory.lookup(expr, {"var": {"region": value}})
            if supported:
                self.assertEqual(list(selected), ["first"])
            else:
                self.assertIs(selected, inventory.UNKNOWN)


if __name__ == "__main__":
    unittest.main()
