"""Compare source and shadow reports by transaction ID. Exit nonzero for any cutover discrepancy."""
import argparse
import hashlib
import json
from pathlib import Path
import re


def read_report(path):
    rows = {}
    for line in path.read_text(encoding="ascii").splitlines():
        fields = line.split("|")
        if len(fields) != 4:
            raise ValueError(f"{path.name} contains a malformed report row")
        tx, status, discount, net = fields
        if not re.fullmatch(r"[A-Z0-9]{8}", tx) or tx in rows:
            raise ValueError(f"{path.name} contains an invalid or duplicate ID {tx}")
        if status not in {"POSTED", "FREIGHT", "UNKNOWN"} or not re.fullmatch(r"\d+", discount) or not re.fullmatch(r"[+-]?\d+", net):
            raise ValueError(f"{path.name} contains malformed pricing values at {tx}")
        rows[tx] = (status, int(discount), int(net))
    if not rows:
        raise ValueError(f"{path.name} contains no pricing rows")
    return rows


def compare(source, shadow):
    left, right = read_report(source), read_report(shadow)
    return {"sourceRows": len(left), "shadowRows": len(right),
            "sourceSha256": hashlib.sha256(source.read_bytes()).hexdigest(),
            "shadowSha256": hashlib.sha256(shadow.read_bytes()).hexdigest(),
            "netCents": sum(row[2] for row in left.values()),
            "missingIds": sorted(left.keys() - right.keys()), "extraIds": sorted(right.keys() - left.keys()),
            "mismatchedIds": sorted(key for key in left.keys() & right.keys() if left[key] != right[key])}


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source", type=Path)
    cli.add_argument("shadow", type=Path)
    args = cli.parse_args()
    result = compare(args.source,args.shadow)
    print(json.dumps(result, indent=2))
    raise SystemExit(any(result[field] for field in ("missingIds", "extraIds", "mismatchedIds")))
