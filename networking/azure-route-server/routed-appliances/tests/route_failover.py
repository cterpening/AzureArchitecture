"""Exchange explicit prefixes through a pair of encrypted FRR appliances and withdraw the preferred path."""

import argparse
from contextlib import ExitStack
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "guest"))
from routing import configuration, render
from tunnel import apply


def docker(*args, **kw):
    return subprocess.run(
        ["docker", *args],
        check=kw.pop("check", True),
        text=kw.pop("text", True),
        capture_output=kw.pop("capture_output", True),
        **kw,
    )


class Lab:
    def __init__(self, image, folder, stack):
        self.tag = "nva-" + uuid.uuid4().hex[:10]
        self.image = image
        self.folder = folder
        self.stack = stack

    def net(self, name):
        value = self.tag + "-" + name
        docker(
            "network",
            "create",
            "--opt",
            "com.docker.network.bridge.enable_ip_masquerade=false",
            value,
        )
        self.stack.callback(docker, "network", "rm", value, check=False)
        return value

    def node(self, name, network, also=()):
        value = self.tag + "-" + name
        docker(
            "run",
            "-d",
            "--name",
            value,
            "--network",
            network,
            "--cap-add",
            "NET_ADMIN",
            "--cap-add",
            "SYS_ADMIN",
            "--sysctl",
            "net.ipv4.ip_forward=1",
            "--ulimit",
            "nofile=8192:8192",
            "--mount",
            f"type=bind,source={self.folder},target=/lab,readonly",
            self.image,
        )
        self.stack.callback(docker, "rm", "-f", value, check=False)
        for net in also:
            docker("network", "connect", net, value)
        self.exec(value, "sh", "-ec", "ip route del default 2>/dev/null || true")
        return value

    def exec(self, node, *args, **kw):
        return docker("exec", "-i", node, *args, **kw)

    def ip(self, node, net):
        return json.loads(docker("inspect", node).stdout)[0]["NetworkSettings"][
            "Networks"
        ][net]["IPAddress"]

    def static(self, node, address):
        self.exec(node, "ip", "address", "add", address + "/32", "dev", "lo")

    def wire(self, node, profile, private):
        def run(cmd, **kw):
            return self.exec(node, *cmd, **kw)

        apply(profile, private, run)

    def keys(self, node):
        private = self.exec(node, "wg", "genkey").stdout.strip()
        return (
            private,
            self.exec(node, "wg", "pubkey", input=private + "\n").stdout.strip(),
        )

    def start(self, node, config):
        conf = self.folder / (node + ".conf")
        conf.write_text(render(config), encoding="ascii")
        self.exec(
            node,
            "sh",
            "-ec",
            "mkdir -p /run/frr; chown frr:frr /run/frr; /usr/lib/frr/zebra -d; /usr/lib/frr/bgpd -d",
        )
        self.exec(node, "vtysh", "-f", "/lab/" + conf.name)

    def route(self, node, prefix):
        raw = self.exec(
            node, "vtysh", "-c", "show bgp ipv4 unicast " + prefix + " json"
        ).stdout
        data = json.loads(raw)
        paths = data.get("paths", [])
        return next(
            (
                p["nexthops"][0]["ip"]
                for p in paths
                if p.get("bestpath", {}).get("overall")
            ),
            None,
        )

    def wait(self, condition, label):
        until = time.monotonic() + 45
        while time.monotonic() < until:
            if condition():
                return
            time.sleep(0.3)
        raise AssertionError(label)

    def ping(self, node, src, dst):
        self.exec(node, "ping", "-I", src, "-c", "2", "-W", "2", dst)


def exercise(lab):
    fabric, underlay = lab.net("fabric"), lab.net("underlay")
    rs = lab.node("route-server", fabric)
    branch = lab.node("branch", underlay)
    edges = [
        lab.node("primary", fabric, [underlay]),
        lab.node("secondary", fabric, [underlay]),
    ]
    spoke, remote = "10.201.99.1", "10.202.99.1"
    local_p, remote_p = spoke + "/32", remote + "/32"
    lab.static(rs, spoke)
    lab.static(branch, remote)
    lab.static(branch, "10.202.99.13")
    edge_ips = [lab.ip(n, fabric) for n in edges]
    rs_ip = lab.ip(rs, fabric)
    rs_peers = []
    branch_peers = []
    wg_peers = []
    for idx, node in enumerate(edges):
        edge_key, edge_pub = lab.keys(node)
        branch_key, branch_pub = lab.keys(branch)
        eip, bip = f"10.203.{idx}.1", f"10.203.{idx}.2"
        wg_peers.append(eip)
        port = 51830 + idx
        wg = {
            "name": "wg" + str(idx),
            "listen_port": port,
            "address": eip + "/30",
            "peer_ip": bip,
            "peer_asn": 65110,
            "endpoint": lab.ip(branch, underlay) + ":" + str(port),
            "peer_public_key": branch_pub,
            "receive": [remote_p],
            "send": [local_p],
        }
        lab.wire(node, wg, edge_key)
        lab.wire(
            branch,
            dict(
                wg,
                address=bip + "/30",
                peer_ip=eip,
                endpoint=lab.ip(node, underlay) + ":" + str(port),
                peer_public_key=edge_pub,
                receive=[local_p],
            ),
            branch_key,
        )
        profile = {
            "asn": 65090,
            "standby": bool(idx),
            "spoke_prefixes": [local_p],
            "remote_prefixes": [remote_p],
            "tunnels": [wg],
        }
        cfg = configuration(profile, edge_ips[idx], [rs_ip])
        cfg["lab_timers"] = True
        lab.start(node, cfg)
        rs_peers.append(
            {
                "address": edge_ips[idx],
                "asn": 65090,
                "receive": [remote_p],
                "send": [local_p],
            }
        )
        # Offer one unapproved prefix as a negative control. The receiving edge rejects it.
        branch_peers.append(
            {
                "address": eip,
                "asn": 65090,
                "receive": [local_p],
                "send": [remote_p, "10.202.99.13/32"],
            }
        )
    lab.start(
        rs,
        {
            "asn": 65515,
            "router_id": rs_ip,
            "lab_timers": True,
            "originate": [local_p],
            "neighbors": rs_peers,
        },
    )
    lab.start(
        branch,
        {
            "asn": 65110,
            "router_id": remote,
            "lab_timers": True,
            "originate": [remote_p, "10.202.99.13/32"],
            "neighbors": branch_peers,
        },
    )

    def paths(i):
        return (
            lab.route(rs, remote_p) == edge_ips[i]
            and lab.route(branch, local_p) == wg_peers[i]
        )

    lab.wait(lambda: paths(0), "Both directions must select the primary edge")
    try:
        lab.ping(rs, spoke, remote)
        lab.ping(branch, remote, spoke)
    except subprocess.CalledProcessError as exc:
        print(exc.stdout, exc.stderr)
        for node in [rs, *edges, branch]:
            print(
                node,
                lab.exec(node, "ip", "route", "show").stdout,
                lab.exec(node, "vtysh", "-c", "show ip route bgp").stdout,
                lab.exec(node, "wg", "show", "all", "transfer").stdout,
                flush=True,
            )
        raise
    assert lab.route(rs, "10.202.99.13/32") is None
    assert lab.route(edges[0], "10.202.99.13/32") is None
    before = time.monotonic()
    docker("stop", "-t", "0", edges[0])
    lab.wait(
        lambda: paths(1), "BGP did not select the surviving edge in both directions"
    )
    lab.ping(branch, remote, spoke)
    lab.ping(rs, spoke, remote)
    print(
        f"Encrypted routes converged on the remaining edge and carried traffic in both directions after {time.monotonic()-before:.2f}s locally. The extra offered prefix was filtered."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--image", default="azure-nva-lab:local")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp, ExitStack() as stack:
        exercise(Lab(args.image, Path(tmp), stack))
