"""Resolve observed peer MAC addresses and enrich host data with independent OEM and switch LLDP exports."""
import argparse
import json
from pathlib import Path

from site_profile import need, read


def mac(value):
    return value.replace("-", "").replace(":", "").lower()


def assemble(nodes, vendor_ports, switch_neighbors):
    def by_mac(rows, label):
        table = {mac(r["mac"]): r for r in rows}
        need(len(table) == len(rows), f"Duplicate MAC in {label}.")
        return table
    observed = by_mac([{"mac": port["mac"], "node": n["name"], "alias": port["alias"]} for n in nodes for port in n["ports"]], "host exports")
    vendor = by_mac(vendor_ports, "OEM hardware inventory")
    tors = by_mac(switch_neighbors, "direct LLDP advertisements")
    result = []
    for host in nodes:
        ports = []
        for p in host["ports"]:
            addr = mac(p["mac"])
            need(addr in vendor, f"No OEM inventory for {host['name']}/{p['alias']}.")
            oem = vendor[addr]
            record = {**p, "firmware": oem["firmware"], "card": oem["card"]}
            if "peer_mac" in p:
                neighbor = observed.get(mac(p["peer_mac"]))
                need(neighbor is not None, f"Storage port {p['alias']} saw a foreign or missing peer MAC.")
                record.update(peer=neighbor["node"], peer_port=neighbor["alias"], rdma_mode=oem["rdma_mode"])
            else:
                need(addr in tors, f"No direct switch LLDP adjacency was supplied for {p['alias']}.")
                record.update(peer=tors[addr]["switch"], peer_port=tors[addr]["switch_port"])
            ports.append(record)
        result.append({**host, "ports": ports})
    return {"nodes": result}


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--nodes", type=Path, nargs="+", required=True)
    p.add_argument("--oem-ports", type=Path, required=True)
    p.add_argument("--switch-neighbors", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    data = assemble([read(n) for n in args.nodes], read(args.oem_ports), read(args.switch_neighbors))
    args.output.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
