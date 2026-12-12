import copy
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from site_profile import compile_site
from inventory import assemble
from fixtures import inputs


class Cabling(unittest.TestCase):
    def test_observed_macs_and_switch_lldp(self):
        layout, inventory, support = inputs(3)
        aliases = {(n["name"], p["alias"]): p["mac"] for n in inventory["nodes"] for p in n["ports"]}
        hosts, vendor, neighbors = [], [], []
        for n in inventory["nodes"]:
            ports = []
            for p in n["ports"]:
                card = {"mac": p["mac"], "firmware": p["firmware"], "card": p["card"]}
                live = {k: p[k] for k in ("mac", "alias", "model", "driver", "up", "speed_gbps")}
                if p.get("rdma"):
                    live.update(rdma=True, peer_mac=aliases[p["peer"], p["peer_port"]])
                    card["rdma_mode"] = p["rdma_mode"]
                else:
                    neighbors.append({"mac": p["mac"], "switch": p["peer"], "switch_port": p["peer_port"]})
                vendor.append(card)
                ports.append(live)
            hosts.append({**n, "ports": ports})
        observed = assemble(hosts, vendor, neighbors)
        self.assertEqual(compile_site(layout, observed, support), compile_site(layout, inventory, support))
        with self.assertRaisesRegex(ValueError, "LLDP"):
            assemble(hosts, vendor, neighbors[1:])
        hosts[0]["ports"][0]["peer_mac"] = "00:00:00:00:00:01"
        with self.assertRaisesRegex(ValueError, "foreign"):
            assemble(hosts, vendor, neighbors)

    def test_profiles_and_physical_drift(self):
        for count in (3, 4):
            layout, inventory, support = inputs(count)
            profile = compile_site(layout, inventory, support)
            self.assertEqual(profile, json.loads((ROOT / "tests" / f"profile-{count}.json").read_text()))
            network = profile["hostNetwork"]
            self.assertTrue(network["storageConnectivitySwitchless"])
            self.assertFalse(network["enableStorageAutoIp"])
            self.assertEqual(len(layout["storage_links"]), count * (count - 1))
            self.assertEqual(sum(len(v["storageAdapterIPInfo"]) for v in network["storageNetworks"]), 2 * count * (count - 1))
            tuned = dict(support, intent_overrides={"Storage": {"overrideAdapterProperty": True, "adapterPropertyOverrides": {"networkDirectTechnology": "RoCEv2"}}})
            self.assertTrue(compile_site(layout, inventory, tuned)["hostNetwork"]["intents"][1]["overrideAdapterProperty"])
            with self.assertRaisesRegex(ValueError, "OEM overrides"):
                compile_site(layout, inventory, dict(support, intent_overrides={"Storage": {"adapter": ["UplinkA"]}}))
            for index, changes, expected in [
                (0, {"peer_port": "wrong"}, "cable peer"), (0, {"default_gateway": "10.0.0.1"}, "default gateway"),
                (0, {"rdma": False}, "RDMA"), (0, {"speed_gbps": 1}, "speed"),
                (0, {"firmware": "unknown"}, "firmware"), (-1, {"peer": "ToR-A"}, "ToR uplink")]:
                with self.subTest(count=count, change=changes), self.assertRaisesRegex(ValueError, expected):
                    observed = copy.deepcopy(inventory)
                    observed["nodes"][0]["ports"][index].update(changes)
                    compile_site(layout, observed, support)
            same_card = copy.deepcopy(inventory)
            same_card["nodes"][0]["ports"][1]["card"] = same_card["nodes"][0]["ports"][0]["card"]
            with self.assertRaisesRegex(ValueError, "separate adapter cards"):
                compile_site(layout, same_card, support)
            for mutation, message in [
                (lambda x: x["storage_links"].pop(), "two independent"), (lambda x: x["storage_links"][0].update(subnet="10.8.0.0/24"), "overlapping")]:
                altered = copy.deepcopy(layout)
                mutation(altered)
                with self.assertRaisesRegex(ValueError, message):
                    compile_site(altered, inventory, support)


if __name__ == "__main__":
    unittest.main()
