import copy
import json
import runpy
import tempfile
import unittest
from pathlib import Path


helpers = runpy.run_path(str(Path(__file__).resolve().parents[1] / "avm-bicep-batches" / "compute_settings.py"))


class ComputeSnapshots(unittest.TestCase):
    def test_vpn_rename_keeps_the_original_addresses_and_rejects_unknown_names(self):
        reference = {"name": "vnetGatewayConfig", "properties": {
            "publicIPAddress": {"id": "/publicIPAddresses/primary"}, "subnet": {"id": "/subnets/GatewaySubnet"},
        }}
        resource = {
            "type": "Microsoft.Network/virtualNetworkGateways", "id": "/gateways/site",
            "properties": {"gatewayType": "Vpn", "enableBgp": True, "ipConfigurations": [copy.deepcopy(reference)]},
        }
        apply = helpers["expected_compute_network"]
        kinds = {resource["type"].lower()}
        apply("another-starter", resource, kinds)
        self.assertEqual(resource["properties"]["ipConfigurations"], [reference])
        apply("vpn-gateway", resource, kinds)
        renamed = resource["properties"]["ipConfigurations"][0]
        self.assertEqual(renamed["name"], "vNetGatewayConfig1")
        for key, value in reference["properties"].items():
            self.assertEqual(renamed["properties"][key], value)
        self.assertEqual(resource["properties"]["bgpSettings"]["bgpPeeringAddresses"],
                         [{"ipconfigurationId": "/gateways/site/ipConfigurations/vNetGatewayConfig1"}])
        with self.assertRaisesRegex(ValueError, "Unexpected original VPN"):
            apply("vpn-gateway", resource, kinds)

    def test_username_snapshot_adaptation_is_limited_to_the_pinned_module(self):
        vm = {"type": "Microsoft.Compute/virtualMachines"}
        template = {
            "metadata": {"name": "Virtual Machines", "_generator": {"templateHash": "18256671874075368463"}},
            "parameters": {"adminUsername": {"type": "securestring"}, "adminPassword": {"type": "securestring"}},
            "resources": [vm],
        }
        original = {
            "type": "Microsoft.Resources/deployments",
            "properties": {"parameters": {"adminUsername": {"value": "[parameters('user')]"}}, "template": template},
        }
        unrelated = copy.deepcopy(original)
        unrelated["properties"]["template"]["metadata"]["_generator"]["templateHash"] = "different"
        document = {"resources": [original, unrelated]}
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "compiled.json"
            path.write_text(json.dumps(document), encoding="utf-8")
            test_path = helpers["make_compute_snapshot_readable"](path)
            deployments = json.loads(test_path.read_text(encoding="utf-8"))["resources"]
            self.assertEqual(json.loads(path.read_text(encoding="utf-8")), document)
            self.assertEqual(deployments[0]["properties"]["parameters"], original["properties"]["parameters"])
            self.assertEqual(deployments[0]["properties"]["template"]["parameters"], {
                "adminUsername": {"type": "string"}, "adminPassword": {"type": "securestring"},
            })
            self.assertEqual(deployments[1], unrelated)

    def test_inline_and_nested_pool_ids_match_and_conflicts_fail(self):
        pool = {"name": "pool", "properties": {"drainPeriodInSeconds": 15}}
        parent = {"type": "Microsoft.Network/loadBalancers", "name": "lb", "id": "/lb",
                  "apiVersion": "2024-05-01", "properties": {"backendAddressPools": [pool]}}
        expand = helpers["expand_compute_children"]
        canonical = list(expand([parent]))
        child = canonical[1]
        self.assertEqual(child["id"], "/lb/backendAddressPools/pool")
        self.assertEqual(canonical, list(expand([parent, child])))
        conflict = dict(child, properties={"drainPeriodInSeconds": 30})
        with self.assertRaisesRegex(ValueError, "Conflicting"):
            list(expand([conflict, parent]))
        parent["properties"]["backendAddressPools"].append(pool)
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            list(expand([parent, child]))

    def test_scale_set_preserves_windows_and_explicit_linux_authentication(self):
        normalize = helpers["normalize_compute"]
        profiles = [{"windowsConfiguration": {}}, {"linuxConfiguration": {"disablePasswordAuthentication": True}}]
        for profile in profiles:
            resource = {"type": "Microsoft.Compute/virtualMachineScaleSets", "properties": {
                "virtualMachineProfile": {"osProfile": profile},
            }}
            normalize(resource)
        self.assertNotIn("linuxConfiguration", profiles[0])
        self.assertTrue(profiles[1]["linuxConfiguration"]["disablePasswordAuthentication"])


if __name__ == "__main__":
    unittest.main()
