"""Offline checks for topology expansion and provenance of example sizing inputs."""

import unittest
from collections import Counter
from pathlib import Path
from unittest.mock import patch

import inventory


def fixture(case):
    source = inventory.ROOT / case
    folder = case + "/terraform" if (source / "terraform").is_dir() else case
    return inventory.extract(case, folder, inventory.parse(folder))


def instances(rows, kind):
    return [r for r in rows if r["type"] == "azurerm_" + kind]


class DeploymentInventoryTests(unittest.TestCase):
    def test_domain_replica_count_does_not_require_addresses(self):
        rows, gaps, places, used = fixture("networking/vpn-gateway/domain-replicas")
        self.assertFalse(gaps)
        self.assertEqual(places, ["eastus2"])
        self.assertEqual(used, ["tests/domain.tftest.hcl#location"])
        hosts = instances(rows, "windows_virtual_machine")
        self.assertEqual([r["attrs"]["size"] for r in hosts], ["Standard_D2s_v5"] * 2)
        self.assertEqual({r["attrs"]["zone"] for r in hosts}, {"1", "2"})
        disks = instances(rows, "managed_disk")
        self.assertEqual([r["attrs"]["disk_size_gb"] for r in disks], [64, 64])
        for nic in instances(rows, "network_interface"):
            self.assertIsNone(nic["attrs"]["ip_configuration"][0]["private_ip_address"])

    def test_wan_has_two_appliances_per_hub_without_assuming_circuit_ids(self):
        case = "networking/virtual-wan/massive-scale"
        rows, gaps, places, used = fixture(case)
        self.assertIn("tests/topology.tftest.hcl#regions", used)
        self.assertEqual(places, ["eastus2", "westus2"])
        groups = instances(rows, "linux_virtual_machine_scale_set")
        self.assertEqual(Counter(g["region"] for g in groups), {"eastus2": 2, "westus2": 2})
        self.assertEqual({g["attrs"]["sku"] for g in groups}, {"Standard_D4s_v5"})
        self.assertEqual(sum(g["attrs"]["instances"] for g in groups), 8)
        self.assertIn("azurerm_express_route_connection.circuits", {g[0] for g in gaps})
        rows, _, _, _ = fixture(case + "/workload-spokes")
        spokes = instances(rows, "virtual_network")
        self.assertEqual(len({s["address"] for s in spokes}), 8)
        self.assertEqual(Counter(r["region"] for r in spokes), {"eastus2": 4, "westus2": 4})

    def test_sap_profiles_preserve_role_sizes_and_filtered_disk_loops(self):
        for case, kind, sizes, disks in (
            ("netweaver-windows", "windows_virtual_machine", 4, {128: 2, 512: 2}),
            ("oracle-production", "linux_virtual_machine", 8, {128: 4, 1024: 2, 2048: 2}),
        ):
            with self.subTest(case=case):
                rows, _, places, used = fixture("industry/sap-on-azure/" + case)
                self.assertEqual(places, ["eastus2"])
                self.assertTrue(any(src.endswith("#profiles") for src in used))
                self.assertEqual(
                    Counter(r["attrs"]["size"] for r in instances(rows, kind)),
                    {"Standard_D8s_v5": sizes, "Standard_E32ds_v5": 2},
                )
                self.assertEqual(
                    Counter(d["attrs"]["disk_size_gb"] for d in instances(rows, "managed_disk")),
                    disks,
                )

    def test_json_profiles_are_traced_without_importing_credentials(self):
        for case, count, size in (
            ("networking/azure-route-server/routed-appliances", 2, "Standard_D2s_v5"),
            ("industry/sap-on-azure/internet-connectivity/workload-side", 4, "Standard_D4s_v5"),
        ):
            with self.subTest(case=case):
                rows, _, places, used = fixture(case)
                self.assertTrue(any(s.startswith("tests/") for s in used))
                if case == "networking/azure-route-server/routed-appliances":
                    self.assertIn("../region.example.json#region", used)
                self.assertTrue(
                    all(
                        s.startswith("tests/") or s == "../region.example.json#region" for s in used
                    )
                )
                self.assertEqual(places, ["eastus2"])
                vms = instances(rows, "linux_virtual_machine")
                self.assertEqual([r["attrs"]["size"] for r in vms], [size] * count)
        selected = inventory._example_input("site", {"size": "Standard_B1s", "token": "omit"})
        self.assertEqual(selected, {"size": "Standard_B1s"})

    def test_two_site_regions_and_disabled_release(self):
        rows, _, places, used = fixture("compute/azure-virtual-desktop/bcdr")
        self.assertEqual(places, ["centralus", "eastus2"])
        self.assertIn("tests/infra.tftest.hcl#regions", used)
        self.assertEqual({r["region"] for r in instances(rows, "storage_account")}, set(places))
        rows, _, places, _ = fixture("database/sql-managed-instance/hsm-tde")
        self.assertEqual(places, ["eastus2", "westus2"])
        self.assertFalse(any(r["type"] == "azapi_resource" for r in rows))

    def test_profile_path_and_test_overrides_are_restricted(self):
        with patch.object(Path, "read_text", side_effect=AssertionError("unexpected file read")):
            for name in ("../../settings.json", "tests/private.json", "/tmp/private.json"):
                value, _ = inventory._read_profile(
                    inventory.ROOT, "site", '${jsondecode(file("' + name + '")).site}'
                )
                self.assertIs(value, inventory.UNKNOWN)
        case = "networking/virtual-wan/massive-scale/terraform"
        files = inventory.parse(case)
        for doc in files.values():
            for block in doc.get("variable", []):
                if "regions" in block:
                    block["regions"]["default"] = ["eastus", "westus"]
        _, _, places, used = inventory.extract("demo", case, files)
        self.assertEqual(places, ["eastus", "westus"])
        self.assertFalse(any(ref.endswith("#regions") for ref in used))

    def test_incomplete_keys_duplicates_and_large_ranges_never_emit_partial_maps(self):
        expr = '${{for i in range(var.n) : "node${i + 1}" => {"index": "${i}"}}}'
        for n in (None, False, 2.5, -2, 1025, inventory.UNKNOWN):
            with self.subTest(n=n):
                self.assertIs(inventory.resolve(expr, {"var": {"n": n}}), inventory.UNKNOWN)
        scope = {"var": {"n": 2}}
        for key in ("duplicate", "${var.missing}"):
            self.assertIs(
                inventory.resolve(expr.replace("node${i + 1}", key), scope), inventory.UNKNOWN
            )
        self.assertEqual(inventory.resolve(expr, {"var": {"n": 0}}), {})
        self.assertIs(inventory._example_input("regions", ["eastus", "East US"]), inventory.UNKNOWN)


if __name__ == "__main__":
    unittest.main()
