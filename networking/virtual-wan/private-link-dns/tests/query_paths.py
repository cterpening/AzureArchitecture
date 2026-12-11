"""Trace Azure Private Link DNS paths with independent CoreDNS authorities, proxies and clients."""

import argparse
from contextlib import ExitStack
import json
from pathlib import Path
import socket
import subprocess
import tempfile
import time

import dns.exception
import dns.message
import dns.query
import dns.rcode
import dns.rdatatype

ROOT = Path(__file__).resolve().parents[1]
TOPOLOGY = json.loads((ROOT / "topology.example.json").read_text())
DOMAIN = "blob.core.windows.net."


def ports(count):
    with ExitStack() as stack:
        bound = []
        for _ in range(count):
            sock = stack.enter_context(socket.socket())
            sock.bind(("127.0.0.1", 0))
            bound.append(sock.getsockname()[1])
        return bound


def fileblock(zone, port, filename):
    return f"{zone}:{port} {{\n bind 127.0.0.1\n log\n file {filename} {zone}\n}}\n"


def forward(zone, port, upstream):
    servers = " ".join(f"127.0.0.1:{p}" for p in upstream)
    return f"{zone}:{port} {{\n bind 127.0.0.1\n log\n forward . {servers} {{\n  policy sequential\n  max_fails 1\n  health_check 200ms\n }}\n}}\n"


def write_zone(path, zone, records):
    path.write_text(
        f"$ORIGIN {zone}\n$TTL 5\n@ IN SOA ns hostmaster (1 60 60 60 5)\n@ IN NS ns\nns IN A 127.0.0.1\n"
        + "\n".join(records)
        + "\n",
        encoding="ascii",
    )


def server(stack, cli, folder, name, config):
    file = folder / (name + ".corefile")
    file.write_text(config, encoding="utf-8")
    log = stack.enter_context((folder / (name + ".log")).open("w", encoding="utf-8"))
    proc = subprocess.Popen(
        [cli, "-conf", str(file)],
        cwd=folder,
        stdout=log,
        stderr=subprocess.STDOUT,
        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
    )

    def stop():
        if proc.poll() is None:
            proc.terminate()
        proc.wait(timeout=10)

    stack.callback(stop)
    return proc, stop


def request(port, name, kind, transport, source="127.0.0.1"):
    query = dns.message.make_query(name, kind)
    func = dns.query.tcp if transport == "tcp" else dns.query.udp
    return func(query, "127.0.0.1", port=port, timeout=2, source=source)


def expect(port, host, address, transport, source="127.0.0.1"):
    response = request(port, host, "A", transport, source)
    if response.rcode() != dns.rcode.NOERROR:
        raise ValueError(f"{host} returned {dns.rcode.to_text(response.rcode())}")
    addresses = [
        r.address for rr in response.answer if rr.rdtype == dns.rdatatype.A for r in rr
    ]
    aliases = [
        r.target.to_text()
        for rr in response.answer
        if rr.rdtype == dns.rdatatype.CNAME
        for r in rr
    ]
    if aliases and not addresses:
        again = request(port, aliases[-1], "A", transport, source)
        addresses = [
            r.address for rr in again.answer if rr.rdtype == dns.rdatatype.A for r in rr
        ]
    assert addresses == [address], (host, addresses, address)
    return aliases


def eventually(fn):
    deadline = time.monotonic() + 15
    while True:
        try:
            return fn()
        except (OSError, dns.exception.Timeout, ValueError):
            if time.monotonic() >= deadline:
                raise
            time.sleep(0.15)


def exercise(cli, multiregion):
    regions = (
        dict(TOPOLOGY["regions"])
        if multiregion
        else {"east": TOPOLOGY["regions"]["east"]}
    )
    shared, public, corporate, branch, wrong, *regional = ports(5 + 2 * len(regions))
    with tempfile.TemporaryDirectory() as tmp, ExitStack() as stack:
        folder = Path(tmp)
        linked = []
        fallback = []
        for index, region in enumerate(regions.values()):
            name = region["storageAccount"]
            alias = f"{name}.privatelink"
            linked.extend(
                [f"{name} IN CNAME {alias}", f"{alias} IN A {region['endpointIp']}"]
            )
            fallback.extend(
                [f"{name} IN CNAME {alias}", f"{alias} IN A 192.0.2.{index+10}"]
            )
        write_zone(folder / "linked.db", DOMAIN, linked)
        write_zone(folder / "public.db", DOMAIN, fallback)
        corp = TOPOLOGY["branchDomain"]
        write_zone(folder / "corp.db", corp, ["erp IN A 192.168.4.20"])
        server(
            stack,
            cli,
            folder,
            "authorities",
            fileblock(DOMAIN, shared, "linked.db")
            + fileblock(DOMAIN, public, "public.db")
            + fileblock(corp, corporate, "corp.db"),
        )
        proxies = {}
        inbound = {}
        stops = {}
        for i, key in enumerate(regions):
            inbound[key], proxies[key] = regional[i * 2 : i * 2 + 2]
            _, stops[key] = server(
                stack,
                cli,
                folder,
                key,
                forward(".", proxies[key], [inbound[key]])
                + forward(".", inbound[key], [shared])
                + forward(corp, inbound[key], [corporate]),
            )
        server(
            stack,
            cli,
            folder,
            "branch",
            forward(DOMAIN, branch, list(inbound.values()))
            + forward(corp, branch, [corporate])
            + forward(".", branch, [public])
            + forward("privatelink." + DOMAIN, wrong, list(inbound.values()))
            + forward(".", wrong, [public]),
        )
        target = next(iter(regions.values()))
        host = target["storageAccount"] + "." + DOMAIN
        eventually(lambda: expect(branch, host, target["endpointIp"], "udp"))
        for protocol in ("udp", "tcp"):
            for _, region in regions.items():
                name = region["storageAccount"] + "." + DOMAIN
                wanted = [region["storageAccount"] + ".privatelink." + DOMAIN]
                assert expect(branch, name, region["endpointIp"], protocol) == wanted
                for port in proxies.values():
                    for source in ("127.0.0.2", "127.0.0.3"):
                        assert (
                            expect(port, name, region["endpointIp"], protocol, source)
                            == wanted
                        )
            for port in proxies.values():
                assert expect(port, "erp." + corp, "192.168.4.20", protocol) == []
            # A branch forwarder matching only the private suffix first consults the public view for the public name.
            expect(wrong, host, "192.0.2.10", protocol)
            assert (
                request(branch, "missing." + DOMAIN, "A", protocol).rcode()
                == dns.rcode.NXDOMAIN
            )
        if multiregion:
            stops["east"]()
            eventually(lambda: expect(branch, host, target["endpointIp"], "tcp"))
            expect(proxies["west"], host, target["endpointIp"], "udp")
        print(
            (
                "Two-region alternate resolver"
                if multiregion
                else "Single-region workload and hub extension"
            ),
            "passed Blob aliases, corporate forwarding, UDP/TCP and negative controls.",
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--coredns", default="coredns")
    binary = parser.parse_args().coredns
    exercise(binary, False)
    exercise(binary, True)
