"""Run two real CoreDNS forwarders on loopback and query the remote zone from each side."""
import argparse
from contextlib import ExitStack
from pathlib import Path
import socket
import subprocess
import tempfile
import time

import dns.exception
import dns.resolver

from verify import answer


def listener(port, zone, remote_zone, remote_port):
    return f"""{zone}:{port} {{
    bind 127.0.0.1
    file {zone}.db {zone}
}}
{remote_zone}:{port} {{
    bind 127.0.0.1
    forward . 127.0.0.1:{remote_port}
}}
"""


def run(executable):
    with tempfile.TemporaryDirectory() as temp, ExitStack() as stack:
        with socket.socket() as first, socket.socket() as second:
            first.bind(("127.0.0.1", 0))
            second.bind(("127.0.0.1", 0))
            azure, onprem = first.getsockname()[1], second.getsockname()[1]
        for zone, name, address in (("az.example", "db", "10.20.2.4"), ("corp.example", "erp", "192.168.10.20")):
            (Path(temp) / (zone + ".db")).write_text(
                f"$ORIGIN {zone}.\n$TTL 60\n@ IN SOA ns hostmaster ( 1 60 60 60 60 )\n"
                f"@ IN NS ns\nns IN A 127.0.0.1\n{name} IN A {address}\n"
            )
        config = Path(temp) / "Corefile"
        config.write_text(listener(azure, "az.example", "corp.example", onprem)
                          + listener(onprem, "corp.example", "az.example", azure))
        proc = subprocess.Popen([executable, "-conf", str(config)], cwd=temp, stdout=subprocess.DEVNULL,
                                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        def stop():
            if proc.poll() is None:
                proc.terminate()
            proc.wait(timeout=10)
        stack.callback(stop)
        queries = [(onprem, "db.az.example", "10.20.2.4"), (azure, "erp.corp.example", "192.168.10.20")]
        deadline = time.monotonic() + 10
        while True:
            if proc.poll() is not None:
                raise RuntimeError(f"CoreDNS exited with status {proc.returncode}")
            try:
                port, name, address = queries[0]
                answer("127.0.0.1", port, name, [address])
                break
            except dns.exception.DNSException:
                if time.monotonic() >= deadline:
                    raise
                time.sleep(0.1)
        for port, host, address in queries:
            for tcp in (False, True):
                answer("127.0.0.1", port, host, [address], tcp)
            for incorrect in (["192.0.2.1"], [address, "192.0.2.1"]):
                try:
                    answer("127.0.0.1", port, host, incorrect)
                except ValueError:
                    continue
                raise AssertionError("Accepted a different address set")
            try:
                answer("127.0.0.1", port, "unknown." + host.split(".", 1)[1], [address])
            except dns.resolver.NXDOMAIN:
                pass
            else:
                raise AssertionError("Unknown name returned an address")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--coredns", default="coredns")
    run(parser.parse_args().coredns)
    print("Both forwarders returned the expected UDP and TCP answers and rejected the negative controls.")
