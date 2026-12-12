"""Exercise two independent direct links per node pair and redundant uplinks with real Linux network interfaces."""
import argparse
from ipaddress import ip_network
import json
from pathlib import Path
import subprocess
import sys
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from site_profile import compile_site
from fixtures import inputs

IMAGE = "mirror.gcr.io/library/python:3.13-alpine@sha256:b47659d21a60135f52f162f9a9234784dcef99bdbaf6cd57c8486bfd0eddb29d"


def docker(*args, check=True):
    p = subprocess.run(["docker", *map(str, args)], text=True, capture_output=True, timeout=45)
    if check and p.returncode:
        raise RuntimeError(p.stderr or p.stdout)
    return p


def exercise(count, image):
    layout, inventory, support = inputs(count)
    compile_site(layout, inventory, support)
    nodes = [n["name"] for n in layout["nodes"]]
    prefix = "switchless-" + uuid4().hex[:10] + "-"
    existing = docker("network", "ls", "-q").stdout.split()
    used = [ip_network(config["Subnet"], strict=False) for net in json.loads(docker("network", "inspect", *existing).stdout)
            for config in net.get("IPAM", {}).get("Config") or [] if config.get("Subnet")]
    addresses = iter(net for net in ip_network("198.18.0.0/15").subnets(new_prefix=28)
                     if not any(a.version == 4 and a.overlaps(net) for a in used))
    nets, started, ports = {}, [], {}
    def network(label):
        net = next(addresses)
        name = prefix + label
        docker("network", "create", "--internal", "--subnet", str(net), name)
        nets[label] = (name, net)
    def address(label, node):
        name, net = nets[label]
        return str(net.network_address + nodes.index(node) + 2)
    def attach(label, n):
        docker("network", "connect", "--ip", address(label, n), nets[label][0], prefix + n)
    def call(label, a, b, key, read=False, expected=0):
        p = docker("exec", prefix + a, "python", "/proof/peer.py", "--source", address(label, a), "--target",
                   address(label, b), "--receipt", key, *(["--read"] if read else []), check=False)
        if p.returncode != expected:
            raise AssertionError(f"{label} {a}->{b}: expected {expected}, received {p.returncode}: {p.stderr}")
        return p.stdout.strip()
    try:
        for tor in layout["tors"]:
            network(tor)
        first, second = layout["tors"]
        for n in nodes:
            docker("run", "--detach", "--rm", "--name", prefix + n, "--network", nets[first][0], "--ip", address(first, n),
                   "--mount", f"type=bind,source={ROOT / 'tests'},target=/proof,readonly", "--user", "65532",
                   "--entrypoint", "python", image, "/proof/peer.py", "--serve")
            started.append(prefix + n)
            attach(second, n)
        for link in layout["storage_links"]:
            label = link["label"]
            network(label)
            a, b = [end["node"] for end in link["ends"]]
            attach(label, a)
            attach(label, b)
            ports.setdefault((a, b), []).append(label)

        baseline = 0
        for (a, b), (primary, alternate) in ports.items():
            key = a + "-" + b
            digest = call(primary, a, b, key)
            if call(alternate, a, b, key, read=True) != digest:
                raise AssertionError("Alternate direct link returned a different receipt.")
            baseline += 2
        a, b = nodes[:2]
        key = a + "-" + b
        primary, alternate = ports[a, b]
        docker("network", "disconnect", nets[primary][0], prefix + a)
        call(primary, a, b, key, read=True, expected=3)
        recovered = call(alternate, a, b, key, read=True)
        for n in nodes:
            docker("network", "disconnect", nets[first][0], prefix + n)
        call(first, a, b, key, read=True, expected=3)
        if call(second, a, b, key, read=True) != recovered or call(alternate, a, b, key, read=True) != recovered:
            raise AssertionError("The dual fault interrupted the independent storage cable or surviving uplink.")
        attach(primary, a)
        for n in nodes:
            attach(first, n)
        if call(primary, a, b, key, read=True) != recovered or call(first, a, b, key, read=True) != recovered:
            raise AssertionError("A repaired cable or uplink did not recover.")
        return {"nodes": count, "direct_cables": len(layout["storage_links"]), "direct_path_checks": baseline,
                "tested_faults": [primary, first], "surviving_receipt_sha256": recovered, "repaired_paths": 2}
    finally:
        for name in reversed(started):
            docker("rm", "--force", name, check=False)
        for name, net in reversed(list(nets.values())):
            docker("network", "rm", name, check=False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--nodes", type=int, choices=[3, 4], nargs="+", default=[3, 4])
    parser.add_argument("--image", default=IMAGE)
    args = parser.parse_args()
    for count in args.nodes:
        print(json.dumps(exercise(count, args.image)), flush=True)
