"""Build reciprocal inter-hub links from reserved Azure addresses and peer public keys."""

import argparse
from copy import deepcopy
import ipaddress
import json
from pathlib import Path


def compile_mesh(east, west, links):
    profiles = {"east": deepcopy(east), "west": deepcopy(west)}
    if east["region"] == west["region"] or east["asn"] == west["asn"]:
        raise ValueError("Inter-hub routing requires distinct regions and edge ASNs")
    networks = [
        ipaddress.IPv4Network(p)
        for region in profiles.values()
        for p in region["spokePrefixes"] + region["remotePrefixes"]
    ]
    transits = [ipaddress.IPv4Network(link["prefix"]) for link in links]
    if any(p.prefixlen != 30 for p in transits):
        raise ValueError("Each inter-hub link needs its own /30")
    # The source profiles describe independent branch networks before the mesh is added.
    all_networks = networks + transits
    if any(
        left.overlaps(right)
        for i, left in enumerate(all_networks)
        for right in all_networks[i + 1 :]
    ):
        raise ValueError("Spoke, branch and transit prefixes must be disjoint")
    advertised = {
        key: profile["spokePrefixes"] + profile["remotePrefixes"]
        for key, profile in profiles.items()
    }
    endpoints = [link[side]["address"] for link in links for side in profiles]
    if len(endpoints) != len(set(endpoints)):
        raise ValueError("Every mesh edge needs its own reserved UDP address")
    for side, other, index in (("east", "west", 0), ("west", "east", 1)):
        p = profiles[side]
        nodes = [link[side]["node"] for link in links]
        if sorted(nodes) != sorted(p["nodes"]):
            raise ValueError("Connect every regional node exactly once")
        p["remotePrefixes"] += advertised[other]
        for link, network in zip(links, transits):
            us, them = link[side], link[other]
            node = p["nodes"][us["node"]]
            for branch in node["tunnels"]:
                branch["send"] = list(dict.fromkeys(branch["send"] + advertised[other]))
            hosts = list(network.hosts())
            node["underlayIpId"] = us["public_ip_id"]
            node["tunnels"].append(
                {
                    "name": "wgmesh",
                    "listen_port": 51821,
                    "listen_from": str(ipaddress.IPv4Address(them["address"])) + "/32",
                    "address": str(hosts[index]) + "/30",
                    "peer_ip": str(hosts[1 - index]),
                    "peer_asn": profiles[other]["asn"],
                    "endpoint": them["address"] + ":51821",
                    "peer_public_key": them["public_key"],
                    "secret_uri": us["secret_uri"],
                    "send": advertised[side],
                    "receive": advertised[other],
                }
            )
    return profiles


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("east", "west", "links", "output"):
        parser.add_argument(arg, type=Path)
    args = parser.parse_args()
    load = lambda path: json.loads(path.read_text())
    profiles = compile_mesh(load(args.east), load(args.west), load(args.links))
    args.output.mkdir(parents=True, exist_ok=False)
    for side, p in profiles.items():
        (args.output / (side + ".json")).write_text(
            json.dumps(p, indent=2) + "\n", encoding="utf-8"
        )


if __name__ == "__main__":
    main()
