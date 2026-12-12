"""Compare the cable schedule with the OEM manifest and independently collected site inventory."""
import argparse
from collections import Counter, defaultdict
import ipaddress
import json
from pathlib import Path
import re


def need(condition, message):
    if not condition:
        raise ValueError(message)


def compile_site(layout, inventory, support):
    nodes = {n["name"]: n for n in layout["nodes"]}
    count = len(nodes)
    need(count in (3, 4) and count == len(layout["nodes"]), "The supported dual-link profile needs three or four distinct nodes.")
    storage, uplinks, tors = layout["storage_adapters"], layout["uplink_adapters"], layout["tors"]
    need(len(storage) == 2 * (count - 1) and len(uplinks) == len(tors) == 2 and len(set(tors)) == 2
         and len(set(storage + uplinks)) == 2 * count, "Check the number of unique RDMA ports and dual ToR uplinks per node.")
    need(support["pattern"] == f"{count}-node-dual-link" and support.get("reference"), "Select the OEM package approved for this exact reference pattern.")
    need(1 <= layout["storage_vlan"] <= 4094, "Supply the OEM-approved storage VLAN.")
    need(len({n["arc_id"].lower() for n in nodes.values()}) == count and
         all(n["arc_id"].lower().endswith("/microsoft.hybridcompute/machines/" + name.lower()) for name, n in nodes.items()),
         "Each node must reference its own Arc machine.")
    management = ipaddress.IPv4Network(layout["management_subnet"])
    management_ips = [ipaddress.IPv4Address(n["management_ip"]) for n in nodes.values()]
    need(len(set(management_ips)) == count and all(ip in management and ip not in (management.network_address, management.broadcast_address)
                                                   for ip in management_ips), "Management IPs must be unique usable addresses in the management subnet.")
    observed = {n["name"]: n for n in inventory["nodes"]}
    need(set(observed) == set(nodes) and len(observed) == len(inventory["nodes"]), "The site must report the same physical nodes as the plan.")
    ports, macs, switchports = {}, set(), set()
    for name in nodes:
        n = observed[name]
        need(n["machine_model"] == support["machine_model"], f"{name} is outside the supplied OEM hardware package.")
        adapters = {p["alias"]: p for p in n["ports"]}
        need(len(adapters) == len(n["ports"]) and set(storage + uplinks) <= set(adapters), f"{name} is missing an intended physical port.")
        for alias in storage + uplinks:
            port = adapters[alias]
            nic = support["storage_nic" if alias in storage else "uplink_nic"]
            need(all(port.get(k) == nic[k] for k in ("model", "driver", "firmware")), f"{name}/{alias} differs from the OEM NIC, driver or firmware.")
            need(port["speed_gbps"] >= max(nic["minimum_gbps"], 10 if alias in storage else 1) and port["up"],
                 f"{name}/{alias} is down or below the required speed.")
            mac = re.sub("[:-]", "", port["mac"]).lower()
            need(re.fullmatch("[0-9a-f]{12}", mac) and mac not in macs, "Inventory contains missing or duplicate MAC addresses.")
            macs.add(mac)
            ports[name, alias] = port
        for alias in storage:
            port = adapters[alias]
            need(port["rdma"] is True and port["rdma_mode"] == support["storage_nic"]["rdma_mode"] and not port.get("default_gateway"),
                 f"{name}/{alias} must have the approved RDMA mode and no default gateway.")
        for alias, tor in zip(uplinks, tors):
            p = adapters[alias]
            connector = (tor, p["peer_port"])
            need(p["peer"] == tor and p["peer_port"] and connector not in switchports, f"{name}/{alias} has the wrong ToR uplink or a reused switch port.")
            switchports.add(connector)

    used, addresses, networks, pairs, cards = set(), set(), [], Counter(), defaultdict(list)
    adapter_ips = defaultdict(list)
    for link in layout["storage_links"]:
        left, right = link["ends"]
        ends = [(e["node"], e["port"]) for e in (left, right)]
        need(left["node"] != right["node"] and all(p in ports and p[1] in storage and p not in used for p in ends),
             "Storage cables must join unused dedicated ports on two different physical nodes.")
        used.update(ends)
        pair = tuple(sorted([left["node"], right["node"]]))
        pairs[pair] += 1
        subnet = ipaddress.IPv4Network(link["subnet"])
        need(not subnet.overlaps(management) and not any(subnet.overlaps(prev) for prev in networks), "Each direct cable needs an independent, nonoverlapping storage subnet.")
        networks.append(subnet)
        for end, other in ((left, right), (right, left)):
            name, alias = end["node"], end["port"]
            ip = ipaddress.IPv4Address(end["ip"])
            need(ip in subnet and ip not in (subnet.network_address, subnet.broadcast_address) and ip not in addresses,
                 "Each storage endpoint needs a distinct usable address on its direct-link subnet.")
            addresses.add(ip)
            p = ports[name, alias]
            need((p["peer"], p["peer_port"]) == (other["node"], other["port"]), f"The observed cable peer differs for {name}/{alias}.")
            cards[pair, name].append(p["card"])
            adapter_ips[alias].append({"physicalNode": name, "ipv4Address": str(ip), "subnetMask": str(subnet.netmask)})
    need(len(pairs) == count * (count - 1) // 2 and all(v == 2 for v in pairs.values()) and len(used) == count * len(storage),
         "Each server pair needs two independent direct storage cables.")
    if support.get("separate_cards"):
        need(all(len(set(entries)) == 2 for entries in cards.values()), "The selected OEM design places redundant paths on separate adapter cards.")
    host = {"storageConnectivitySwitchless": True, "enableStorageAutoIp": False,
            "intents": [{"name": "ManagementCompute", "trafficType": ["Management", "Compute"], "adapter": uplinks},
                        {"name": "Storage", "trafficType": ["Storage"], "adapter": storage}],
            "storageNetworks": [{"name": alias, "networkAdapterName": alias, "vlanId": str(layout["storage_vlan"]),
                                 "storageAdapterIPInfo": sorted(adapter_ips[alias], key=lambda p: p["physicalNode"])} for alias in storage]}
    overrides = support.get("intent_overrides", {})
    need(set(overrides) <= {"ManagementCompute", "Storage"}, "The OEM override must target a declared Network ATC intent.")
    allowed = {"overrideAdapterProperty", "adapterPropertyOverrides", "overrideQosPolicy", "qosPolicyOverrides",
               "overrideVirtualSwitchConfiguration", "virtualSwitchConfigurationOverrides"}
    for intent in host["intents"]:
        custom = overrides.get(intent["name"], {})
        need(set(custom) <= allowed, "OEM overrides may customize adapter, QoS or virtual-switch settings only.")
        intent.update(custom)
    return {"arcNodeResourceIds": [n["arc_id"] for n in nodes.values()],
            "physicalNodes": [{"name": name, "ipv4Address": n["management_ip"]} for name, n in nodes.items()], "hostNetwork": host}


def read(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for name in ["layout", "inventory", "support", "output"]:
        parser.add_argument(name, type=Path)
    a = parser.parse_args()
    result = compile_site(read(a.layout), read(a.inventory), read(a.support))
    a.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(f"Validated {len(result['physicalNodes'])} nodes and {len(read(a.layout)['storage_links'])} direct storage cables.")
