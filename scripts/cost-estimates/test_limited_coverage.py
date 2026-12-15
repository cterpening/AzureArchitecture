"""Check the test-only inputs that unlock otherwise unpriced private endpoints."""

import unittest
from pathlib import Path
from unittest.mock import patch

import batch
import inventory

ATLAS = "compute/azure-container-apps-jobs/atlas-private-link"
FOUNDRY = "ai-ml/basic-foundry-chat/landing-zone"


def endpoints(resources):
    return [r for r in resources if r["type"] == "azurerm_private_endpoint"]


class EndpointFixtureTests(unittest.TestCase):
    def test_private_endpoint_count_and_traffic_per_instance(self):
        for case, region, source, addresses in (
            (ATLAS, "eastus2", "private.tftest.hcl#settings", ["database"]),
            (
                FOUNDRY,
                "eastus",
                "landing-zone.tftest.hcl#mock service plan location",
                ['workload["sites"]', 'workload["account"]'],
            ),
        ):
            with self.subTest(case=case):
                folder = case + "/terraform"
                resources, gaps, places, used = inventory.extract(
                    case, folder, inventory.parse(folder)
                )
                self.assertFalse(gaps)
                self.assertEqual(places, [region])
                self.assertEqual(used, ["tests/" + source])
                self.assertCountEqual(
                    [r["address"] for r in endpoints(resources)],
                    ["azurerm_private_endpoint." + address for address in addresses],
                )
                for r in endpoints(resources):
                    self.assertEqual((r["region"], r["count"]), (region, 1))
                    charges, _ = batch.mapping(r, resources)
                    self.assertCountEqual(
                        [(service, fields, basis) for service, fields, basis, _ in charges],
                        [
                            ("Starter_PrivateEndpoint", {"Quantity": 730}, "capacity"),
                            (
                                "Networking_VirtualNetwork",
                                {
                                    "PeeringScope": "IntraRegion",
                                    "IngressGB": 0,
                                    "EgressGB": 0,
                                    "PrivateLinkProcessedIngressGB": 1,
                                    "PrivateLinkProcessedEgressGB": 1,
                                },
                                "example",
                            ),
                        ],
                    )

    def test_reused_and_unknown_foundry_endpoint(self):
        folder = FOUNDRY + "/terraform"
        files = inventory.parse(folder)
        (flag,) = [
            block["create_foundry_endpoint"]
            for block in files["main.tf"]["variable"]
            if "create_foundry_endpoint" in block
        ]
        flag["default"] = False
        resources, gaps, _, _ = inventory.extract(FOUNDRY, folder, files)
        self.assertFalse(gaps)
        (site,) = endpoints(resources)
        self.assertEqual(site["address"], 'azurerm_private_endpoint.workload["sites"]')
        del flag["default"]
        resources, gaps, _, _ = inventory.extract(FOUNDRY, folder, files)
        self.assertFalse(endpoints(resources))
        self.assertIn("azurerm_private_endpoint.workload", {g[0] for g in gaps})

    def test_missing_fixture_does_not_invent_a_region(self):
        for case in (ATLAS, FOUNDRY):
            folder = case + "/terraform"
            files = inventory.parse(folder)
            with self.subTest(case=case), patch.object(Path, "glob", return_value=[]):
                resources, _, places, used = inventory.extract(case, folder, files)
                self.assertFalse(used)
                self.assertFalse(places)
                self.assertTrue(endpoints(resources))
                self.assertTrue(all(r["region"] is None for r in endpoints(resources)))

    def test_atlas_settings_only_supply_a_supported_region(self):
        for region in ("eastus2", "westeurope"):
            settings = {"region": region, "project_id": "omit", "subnet_id": "omit"}
            self.assertEqual(inventory._example_input("settings", settings), {"region": region})
        for settings in (
            {"region": "eastus"},
            {"region": "${var.location}"},
            {"region": "eastus2", "primary": {}},
        ):
            self.assertIs(inventory._example_input("settings", settings), inventory.UNKNOWN)
