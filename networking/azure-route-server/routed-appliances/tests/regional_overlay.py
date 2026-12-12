"""Route between two sites and two regional spokes over an authenticated inter-hub overlay."""

import argparse
from contextlib import ExitStack
from pathlib import Path
import tempfile

from route_failover import Lab, configuration


def exercise(lab):
    regions = []
    core = lab.net("backbone")
    for i, label in enumerate(("east", "west")):
        fabric = lab.net(label + "-azure")
        access = lab.net(label + "-branch")
        spine = lab.node(label + "-fabric", fabric)
        edge = lab.node(label + "-edge", fabric, [access, core])
        site = lab.node(label + "-site", access)
        spoke = f"10.211.{i}.11"
        branch = f"10.221.{i}.11"
        lab.static(spine, spoke)
        lab.static(site, branch)
        regions.append(
            dict(
                index=i,
                edge=edge,
                edge_ip=lab.ip(edge, fabric),
                spine=spine,
                spine_ip=lab.ip(spine, fabric),
                site=site,
                access=access,
                spoke=spoke,
                branch=branch,
                asn=65090 + i,
            )
        )

    def pair(
        left,
        right,
        net,
        name,
        octet,
        left_as,
        right_as,
        left_receives,
        right_receives,
        port,
    ):
        result = []
        keys = [lab.keys(left), lab.keys(right)]
        for i, (node, other) in enumerate(((left, right), (right, left))):
            ip = f"10.213.{octet}.{i+1}"
            peer = f"10.213.{octet}.{2-i}"
            profile = {
                "name": name,
                "listen_port": port,
                "address": ip + "/30",
                "peer_ip": peer,
                "peer_asn": (right_as, left_as)[i],
                "endpoint": lab.ip(other, net) + ":" + str(port),
                "peer_public_key": keys[1 - i][1],
                "receive": (left_receives, right_receives)[i],
                "send": (right_receives, left_receives)[i],
            }
            lab.wire(node, profile, keys[i][0])
            result.append(profile)
        return result

    east, west = regions
    advertised = lambda r: [r["branch"] + "/32", r["spoke"] + "/32"]
    core_tunnels = pair(
        east["edge"],
        west["edge"],
        core,
        "wgmesh",
        10,
        east["asn"],
        west["asn"],
        advertised(west),
        advertised(east),
        51821,
    )
    for i, r in enumerate(regions):
        opposite = regions[1 - i]
        local = r["spoke"] + "/32"
        branch = r["branch"] + "/32"
        remote = advertised(opposite)
        spoke_routes = [local, *remote]
        local_tunnel, branch_tunnel = pair(
            r["edge"],
            r["site"],
            r["access"],
            "wgsite",
            i,
            r["asn"],
            65120 + i,
            [branch],
            spoke_routes,
            51820,
        )
        role = {
            "asn": r["asn"],
            "standby": False,
            "spoke_prefixes": [local],
            "remote_prefixes": [branch, *remote],
            "tunnels": [local_tunnel, core_tunnels[i]],
        }
        config = configuration(role, r["edge_ip"], [r["spine_ip"]])
        config["lab_timers"] = True
        lab.start(r["edge"], config)
        lab.start(
            r["site"],
            {
                "asn": 65120 + i,
                "router_id": r["branch"],
                "lab_timers": True,
                "originate": [branch],
                "neighbors": [
                    {
                        "address": branch_tunnel["peer_ip"],
                        "asn": r["asn"],
                        "receive": spoke_routes,
                        "send": [branch],
                    }
                ],
            },
        )
        lab.start(
            r["spine"],
            {
                "asn": 65515,
                "router_id": r["spine_ip"],
                "lab_timers": True,
                "originate": [local],
                "neighbors": [
                    {
                        "address": r["edge_ip"],
                        "asn": r["asn"],
                        "receive": [branch, *remote],
                        "send": [local],
                    }
                ],
            },
        )

    def ready():
        return all(
            lab.route(r["site"], other["branch"] + "/32")
            and lab.route(r["spine"], other["spoke"] + "/32")
            for r, other in ((east, west), (west, east))
        )

    lab.wait(
        ready, "Inter-region routes failed to cross the two Route Server AS boundaries"
    )
    for r, other in ((east, west), (west, east)):
        lab.ping(r["site"], r["branch"], other["branch"])
        lab.ping(r["spine"], r["spoke"], other["spoke"])
    lab.exec(east["edge"], "ip", "link", "set", "wgmesh", "down")
    lab.wait(
        lambda: not lab.route(east["site"], west["branch"] + "/32")
        and not lab.route(west["site"], east["branch"] + "/32"),
        "The withdrawn overlay left a cross-region route",
    )
    lab.ping(east["site"], east["branch"], east["spoke"])
    lab.ping(west["site"], west["branch"], west["spoke"])
    lab.exec(east["edge"], "ip", "link", "set", "wgmesh", "up")
    lab.wait(ready, "The reconnected inter-hub overlay did not advertise both regions")
    lab.ping(east["site"], east["branch"], west["spoke"])
    print(
        "Two regional BGP hubs carried site-to-site and spoke traffic over WireGuard. Losing the mesh withdrew remote routes, retained both local paths and recovered after reconnect."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--image", default="azure-nva-lab:local")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp, ExitStack() as stack:
        exercise(Lab(args.image, Path(tmp), stack))
