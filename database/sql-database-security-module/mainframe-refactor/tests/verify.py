"""Compare two implementations and exercise rollback through an independent TDS connection."""
import argparse
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys
import tempfile
import time
from uuid import uuid4

HERE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(HERE))
from reconcile import compare
STORE = "jonathanpotts/babelfishpg@sha256:a2c5e6381b2984c251d25ac22171d095e95e5156e45770dd6c0da10384c7712b"
CUSTOMERS = ("C00001W", "C00002R")
# Approved controls are literal whole cents, independent of either pricing implementation.
CASES = [
    ("ORDER001", "C00001", 20, 0, "POSTED", 2, 18),
    ("ORDER002", "C00002", 9999, 25, "POSTED", 0, 10024),
    ("ORDER003", "C00002", 10000, 25, "POSTED", 250, 9775),
    ("ORDER004", "C00002", -10020, 34, "POSTED", 251, -9803),
    ("ORDER005", "C99999", 485, 0, "UNKNOWN", 0, 0),
    ("ORDER006", "C00001", 300, -1, "FREIGHT", 0, 0),
    ("ORDER007", "C00001", 9999999, 1, "POSTED", 750000, 9250000),
    ("ORDER008", "C00002", 0, 19, "POSTED", 0, 19),
]


def packed(value, digits):
    return bytes.fromhex(f"{abs(value):0{digits}d}" + ("d" if value < 0 else "c"))


def order(tx, account, gross, freight, codec):
    return (tx + account).encode(codec) + packed(gross, 7) + packed(freight, 5)


def report(text):
    rows = {}
    for line in text.splitlines():
        tx, status, discount, net = line.split("|")
        assert tx not in rows, f"Duplicate {tx}"
        rows[tx] = (status, int(discount), int(net))
    return rows


def run(args, **opts):
    return subprocess.run(args, check=True, text=True, **opts)


def check():
    name = "price-" + uuid4().hex[:12]
    old, new = name + "-cobol", name + "-java"
    server = name + "-sql"
    env = dict(os.environ, FIXTURE_PASSWORD=secrets.token_urlsafe(24))
    def docker(*args, **opts):
        return run(["docker", *args], env=env, **opts)

    with tempfile.TemporaryDirectory() as directory:
        inputs = Path(directory)
        for codec, ext in (("cp037", "ebc"), ("ascii", "native")):
            (inputs / ("customers." + ext)).write_bytes("".join(CUSTOMERS).encode(codec))
            (inputs / ("orders." + ext)).write_bytes(b"".join(order(*row[:4], codec) for row in CASES))
        mounts = ["--mount", f"type=bind,src={inputs},dst=/input,readonly"]
        def java(action, expect=None):
            command = ["docker", "run", "--rm", "--network", name, *mounts, "-e", "FIXTURE_PASSWORD", new, action]
            result = subprocess.run(command, env=env, text=True, capture_output=True)
            if expect:
                assert result.returncode and expect in result.stderr, result.stderr
            elif result.returncode:
                raise RuntimeError(result.stderr)
            return result.stdout

        try:
            docker("build", "-t", old, str(HERE / "reference"))
            docker("build", "--target", "fixture", "-t", new, str(HERE))
            docker("network", "create", "--internal", name)
            docker("run", "-d", "--name", server, "--network", name, "--network-alias", "store",
                   STORE, "-u", "pricing", "-p", env["FIXTURE_PASSWORD"], stdout=subprocess.DEVNULL)
            for _ in range(90):
                ready = subprocess.run(["docker", "exec", server, "bash", "-c",
                    'test "$(cat /proc/1/comm)" = postgres && echo > /dev/tcp/127.0.0.1/1433'], capture_output=True)
                if ready.returncode == 0:
                    break
                time.sleep(1)
            else:
                raise TimeoutError("TDS server did not become ready")

            expected = {tx: (status, discount, net) for tx, _, _, _, status, discount, net in CASES}
            source_text = docker("run", "--rm", "--network", "none", *mounts, old, capture_output=True).stdout
            source = report(source_text)
            assert source == expected, source
            java("schema")
            java("post")
            target_text = java("report")
            assert report(target_text) == source
            reference, shadow = inputs / "source.txt", inputs / "shadow.txt"
            reference.write_text(source_text, encoding="ascii")
            shadow.write_text(target_text, encoding="ascii")
            assert compare(reference, shadow)["mismatchedIds"] == []
            shadow.write_text(target_text.replace("ORDER001|POSTED|2|18", "ORDER001|POSTED|2|17"), encoding="ascii")
            assert compare(reference, shadow)["mismatchedIds"] == ["ORDER001"]
            java("post")
            assert report(java("report")) == expected

            original = (inputs / "orders.ebc").read_bytes()
            fresh = order("ORDER009", "C00001", 10, 1, "cp037")
            conflicting = order("ORDER001", "C00001", 21, 0, "cp037")
            for tail, reason in ((conflicting, "Reused transaction ID"), (fresh[:15], "Truncated fixed record"),
                                 (fresh[:14] + bytes([0xab]) + fresh[15:], "Invalid packed digit"),
                                 (fresh[:17] + bytes([0x11]) + fresh[18:], "Invalid packed sign")):
                (inputs / "orders.ebc").write_bytes(fresh + tail)
                java("post", reason)
                assert report(java("report")) == source, "Partial write after a rejected batch"
            (inputs / "orders.ebc").write_bytes(original)
            (inputs / "customers.ebc").write_bytes("C00001RC00002R".encode("cp037"))
            java("post", "Customer master changed")
            assert report(java("report")) == source
            print(json.dumps({"source": "GnuCOBOL", "target": "Java 17 / JDBC TDS", "receipts": len(source),
                              "duplicateReceipts": 0, "mismatches": 0, "rejectedBatches": 5,
                              "netCents": sum(row[2] for row in source.values())}))
        finally:
            for command in (["container", "rm", "-f", server], ["network", "rm", name], ["image", "rm", old, new]):
                subprocess.run(["docker", *command], capture_output=True)


if __name__ == "__main__":
    argparse.ArgumentParser(description=__doc__).parse_args()
    check()
