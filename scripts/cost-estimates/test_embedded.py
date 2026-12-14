"""Offline checks for the ARM file linked by the two-tier workload."""

import unittest
from collections import Counter
from copy import deepcopy
from unittest.mock import patch

import embedded
import infrastructure
import inventory


class EmbeddedTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.folder = embedded.CASE + "/terraform"
        cls.native, _, _, cls.used = inventory.extract(
            embedded.CASE, cls.folder, inventory.parse(cls.folder)
        )
        cls.args = (embedded.CASE, cls.folder, cls.native, cls.used)
        cls.inputs = embedded._read_inputs(cls.folder, cls.native, cls.used)

    def test_explicit_arm_capacity_and_traceability(self):
        rows, gaps = embedded.expand(*self.args)
        self.assertEqual(len(rows), 7)
        self.assertEqual(len({r["address"] for r in rows}), 7)
        self.assertEqual({r["region"] for r in rows}, {"eastus2"})
        self.assertEqual({r["file"] for r in rows}, {"../tiers.json"})
        self.assertEqual({r["case"] for r in rows}, {embedded.CASE})
        groups = [r for r in rows if r["type"] == "azurerm_linux_virtual_machine_scale_set"]
        self.assertEqual([r["count"] for r in groups], [1, 1])
        self.assertEqual([r["attrs"]["instances"] for r in groups], [3, 3])
        self.assertEqual({r["attrs"]["sku"] for r in groups}, {"Standard_D2s_v5"})
        disks = [r for r in rows if r["type"] == "azurerm_managed_disk"]
        self.assertEqual({r["attrs"]["disk_size_gb"] for r in disks}, {32})
        self.assertEqual(
            {r["attrs"]["storage_account_type"]: r["count"] for r in disks},
            {"Premium_LRS": 3, "Premium_ZRS": 3},
        )
        (gateway,) = (r for r in rows if r["type"] == "azurerm_application_gateway")
        self.assertEqual(gateway["count"], 1)
        self.assertEqual(gateway["attrs"]["sku"][0]["capacity"], 2)
        charges, _ = infrastructure.map_resource(gateway, rows)
        self.assertEqual([inputs["Quantity"] for _, inputs, _, _ in charges], [730, 14600])
        self.assertEqual(sum(r["type"] == "azurerm_public_ip" for r in rows), 2)
        self.assertTrue(any("OS disk" in issue[2] for issue in gaps))
        self.assertTrue(any("NAT gateway" in issue[2] for issue in gaps))

    def test_gateway_expressions_preserve_the_fee_without_guessing_capacity(self):
        for minimum, quantities in [
            (None, [730]),
            ("[parameters('min')]", [730]),
            (3, [730, 21900]),
        ]:
            with self.subTest(minimum=minimum):
                template, profile, region, platform = deepcopy(self.inputs)
                gateway = next(r for r in template["resources"] if r["type"] == embedded.GATEWAY)
                props = gateway["properties"]
                del props["sku"]["capacity"]
                if minimum is not None:
                    props["autoscaleConfiguration"] = {"minCapacity": minimum, "maxCapacity": 8}
                rows, _ = embedded._expand(template, profile, region, platform)
                (item,) = (r for r in rows if r["type"] == "azurerm_application_gateway")
                charges, gaps = infrastructure.map_resource(item, rows)
                self.assertEqual([x[1]["Quantity"] for x in charges], quantities)
                self.assertTrue(gaps)

    def test_hub_profile_disables_the_nat_address_and_two_zones_reduce_disk_count(self):
        template, profile, region, _ = self.inputs
        rows, gaps = embedded._expand(template, dict(profile, zones=["1", "2"]), region, True)
        counts = Counter()
        for r in rows:
            counts[r["type"]] += r["count"]
        self.assertEqual(counts["azurerm_managed_disk"], 4)
        self.assertEqual(counts["azurerm_public_ip"], 1)
        self.assertFalse(any("egress-ip" in r["address"] for r in rows))
        self.assertTrue(any("platform peering" in issue[2] for issue in gaps))

    def test_unrelated_or_unverified_deployments_are_never_expanded(self):
        self.assertEqual(embedded.expand("other", "", [], []), ([], []))
        for resources, used in ((self.native, []), ([], self.used)):
            rows, gaps = embedded.expand(embedded.CASE, self.folder, resources, used)
            self.assertFalse(rows)
            self.assertTrue(gaps)

    def test_schema_changes_withhold_the_whole_projection(self):
        for field in ("region", "zones", "capacity", "condition", "duplicate", "priority"):
            with self.subTest(field=field):
                template, profile, region, platform = deepcopy(self.inputs)
                group = next(r for r in template["resources"] if r["type"] == embedded.VMSS)
                if field == "region":
                    profile["location"] = "westus"
                elif field == "zones":
                    profile["zones"] = ["1", "1"]
                elif field == "capacity":
                    group["sku"]["capacity"] = 4
                elif field == "condition":
                    group["condition"] = False
                elif field == "duplicate":
                    template["resources"].append(group)
                elif field == "priority":
                    group["properties"]["virtualMachineProfile"]["priority"] = "Spot"
                with patch.object(
                    embedded, "_read_inputs", return_value=(template, profile, region, platform)
                ):
                    rows, gaps = embedded.expand(*self.args)
                self.assertFalse(rows)
                self.assertTrue(gaps)


if __name__ == "__main__":
    unittest.main()
