"""Check the source contracts and operating quantities independently of cost publishing."""

import unittest
from collections import Counter
from decimal import Decimal
from unittest.mock import patch

import infrastructure_demand as d


class InfrastructureTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = d.scenarios()

    def check_pair(self, path, driver, unit, low, high):
        amounts = sorted(
            r["quantity"]
            for r in self.rows
            if (r["path"], r["driver"], r["unit"]) == (path, driver, unit)
        )
        self.assertEqual(amounts, [low, high], driver)

    def test_two_levels_per_driver_and_no_charges(self):
        paths = {
            d.DATA,
            d.FLUX,
            d.ARC,
            d.SQL,
            d.LOCAL,
            d.AKS,
            d.NEXUS,
            d.ORBITAL,
            d.MANAGER,
            d.LINK,
            d.WAN,
        }
        self.assertEqual({r["path"] for r in self.rows}, paths)
        self.assertEqual(len(self.rows), 36)
        counts = Counter((r["path"], r["driver"]) for r in self.rows)
        self.assertEqual(set(counts.values()), {2})
        self.assertEqual(len({(r["path"], r["driver"], r["scenario"]) for r in self.rows}), 36)
        for row in self.rows:
            self.assertEqual(
                set(row),
                {
                    "path",
                    "driver",
                    "scenario",
                    "quantity",
                    "unit",
                    "assumptions",
                    "source",
                    "exclusions",
                },
            )
            self.assertTrue(row["source"].startswith(row["path"] + "/"))
            self.assertTrue((d.ROOT / row["source"]).is_file())
            self.assertTrue(all(row.values()))

    def test_controller_profile_is_bound_and_each_request_counted_once(self):
        fixture = d._read(d.DATA, "terraform/tests/controller.tftest.hcl")
        self.assertEqual(
            fixture["variables"][0]["controller_profile"],
            '${jsondecode(file("../tests/fixtures/control.json"))}',
        )
        self.check_pair(d.DATA, "Controller CPU request", "millicores", 600, 1200)
        self.check_pair(d.DATA, "Controller memory request", "GiB", 2, 4)
        self.check_pair(d.DATA, "Controller volume requests", "GiB", 16 + 12, 2 * (16 + 12))

    def test_optional_flux_source_and_distinct_workspace_streams(self):
        config = d._read(d.FLUX, "terraform/adaptive-apps.tf")
        self.assertIsNone(config["variable"][0]["adaptive_delivery"]["default"])
        adaptive = d._resource(config, "azurerm_kubernetes_flux_configuration", "adaptive")
        self.assertEqual(len(adaptive["kustomizations"]), 2)
        self.check_pair(d.FLUX, "Scheduled Flux intervals", "intervals/30 days", 14400, 43200)
        for path in (d.FLUX, d.ARC):
            self.check_pair(path, "Connected node capacity", "vCores", 12, 24)
        variables = d._read(d.ARC, "terraform/variables.tf")["variable"]
        self.assertEqual(
            [v["enable_monitoring"]["default"] for v in variables if "enable_monitoring" in v],
            [True],
        )
        self.check_pair(d.ARC, "Workspace this stream", "GB/30 days", 9, 18)
        self.check_pair(
            d.ARC, "Workspace main stream", "GB/30 days", Decimal("0.9"), Decimal("1.8")
        )
        self.check_pair(d.SQL, "SQL inventory before entitlements", "core-hours/month", 2920, 5840)

    def test_local_guests_and_physical_cores_have_separate_units(self):
        self.check_pair(d.LOCAL, "Physical CPU inventory", "physical cores", 48, 64)
        guests = d._resource(d._read(d.AKS, "terraform/main.tf"), "azapi_resource", "provisioned")
        self.assertEqual(
            guests["body"]["properties"]["networkProfile"]["loadBalancerProfile"], {"count": 0}
        )
        self.check_pair(d.AKS, "Azure Local guests", "Standard_A4_v2 guests", 3 + 3, 5 + 3)

    def test_industry_quantities_do_not_infer_servers_or_downlink_bitrate(self):
        self.check_pair(d.NEXUS, "Racks to quote", "racks", 1, 2)
        self.check_pair(d.ORBITAL, "Reserved downlink", "minutes/month", 240, 960)
        gb = Decimal(8 * 60 * 1_000_000) / 8 / 10**9
        self.check_pair(d.ORBITAL, "Received payload", "GB/month", gb * 30, gb * 120)

    def test_networks_and_direction_are_counted_once(self):
        self.check_pair(d.MANAGER, "Managed network coverage", "VNet-hours/month", 730, 7300)
        self.check_pair(d.LINK, "Provider load balancing", "rule-hours/month", 730, 3650)
        self.check_pair(d.LINK, "Consumer connectivity", "endpoint-hours/month", 730, 7300)
        self.check_pair(d.WAN, "One-way spoke traffic", "GB/month", 8 // 2 * 100, 12 // 2 * 100)

    def test_recheck_when_consumer_endpoints_are_created_in_source(self):
        original = d._read

        def changed(path, source):
            doc = original(path, source)
            if path == d.LINK:
                doc["resource"].append({"azurerm_private_endpoint": {"new": {}}})
            return doc

        with (
            patch.object(d, "_read", side_effect=changed),
            self.assertRaisesRegex(ValueError, "provider frontend"),
        ):
            d.scenarios()
