"""Generate synthetic, independently editable examples for the two dual-link reference patterns."""
import argparse
from itertools import combinations
import json
from pathlib import Path


def inputs(count):
    if count not in (3, 4):
        raise ValueError("Use three or four nodes.")
    nodes = [f"node{i + 1}" for i in range(count)]
    slots = 2 * (count - 1)
    storage = [f"Storage{i + 1}" for i in range(slots)]
    uplinks, tors = ["UplinkA", "UplinkB"], ["ToR-A", "ToR-B"]
    support = {"pattern": f"{count}-node-dual-link", "reference": "SYNTHETIC local fixture",
               "machine_model": "Fixture server", "separate_cards": True,
               "storage_nic": {"model": "Fixture dual-port RDMA", "driver": "1.2", "firmware": "3.4", "minimum_gbps": 25, "rdma_mode": "RoCEv2"},
               "uplink_nic": {"model": "Fixture SET", "driver": "2.1", "firmware": "4.3", "minimum_gbps": 10}}
    arc = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/site/providers/Microsoft.HybridCompute/machines/"
    layout = {"nodes": [{"name": n, "arc_id": arc + n, "management_ip": f"10.8.0.{i + 10}"} for i, n in enumerate(nodes)],
              "management_subnet": "10.8.0.0/24", "storage_vlan": 711, "storage_adapters": storage, "uplink_adapters": uplinks, "tors": tors,
              "storage_links": []}
    observed = {n: {} for n in nodes}
    for index, (a, b) in enumerate(combinations(nodes, 2)):
        for lane in range(2):
            number = 2 * index + lane + 1
            ends = []
            for local, peer in [(a, b), (b, a)]:
                others = [n for n in nodes if n != local]
                port = storage[2 * others.index(peer) + lane]
                ends.append({"node": local, "port": port, "ip": f"10.9.{number}.{nodes.index(local) + 2}"})
            layout["storage_links"].append({"label": f"{a}-{b}-{lane + 1}", "subnet": f"10.9.{number}.0/24", "ends": ends})
            for end, other in ((ends[0], ends[1]), (ends[1], ends[0])):
                observed[end["node"]][end["port"]] = {"peer": other["node"], "peer_port": other["port"],
                                                      "card": f"HBA{lane + 1}", "rdma": True, "rdma_mode": "RoCEv2"}
    inventory = {"nodes": []}
    for n, name in enumerate(nodes):
        for index, alias in enumerate(uplinks):
            observed[name][alias] = {"peer": tors[index], "peer_port": f"eth1/{n+1}", "card": f"LAN{index+1}"}
        ports = []
        for p, alias in enumerate(storage + uplinks):
            nic = support["storage_nic" if alias in storage else "uplink_nic"]
            ports.append({"alias": alias, **{k: nic[k] for k in ("model", "firmware", "driver")}, "up": True,
                          "speed_gbps": nic["minimum_gbps"], "mac": f"02:00:00:00:{n:02x}:{p:02x}", **observed[name][alias]})
        inventory["nodes"].append({"name": name, "machine_model": support["machine_model"], "ports": ports})
    return layout, inventory, support


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("count", type=int, choices=[3, 4])
    p.add_argument("directory", type=Path)
    args = p.parse_args()
    args.directory.mkdir(parents=True, exist_ok=True)
    for name, data in zip(("layout", "inventory", "support"), inputs(args.count)):
        (args.directory / (name + ".json")).write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
