"""Compare complete, immutable database-to-file receipts and return a cutover decision."""
import argparse
import hashlib
import json
from pathlib import Path
import re


def receipt(path):
    lines = path.read_text(encoding="utf-8").splitlines()
    if not lines or not re.fullmatch(r"snapshot\t[A-Za-z0-9_-]{1,80}", lines[0]):
        raise ValueError("Missing snapshot marker")
    rows = {}
    for line in lines[1:]:
        parts = line.split("\t")
        if (len(parts) != 5 or not all(re.fullmatch(r"[A-Za-z0-9_-]{1,80}", p) for p in parts[:2])
                or not re.fullmatch(r"[0-9]+", parts[3]) or not re.fullmatch(r"[0-9a-f]{64}", parts[4])):
            raise ValueError("Malformed case document receipt")
        key = tuple(parts[:2])
        if key in rows:
            raise ValueError("Duplicate document key")
        rows[key] = tuple(parts[2:])
    if not rows:
        raise ValueError("Empty case document receipt")
    return lines[0].split("\t")[1], rows


def compare(source, target):
    marker, before = receipt(source)
    other, after = receipt(target)
    missing = before.keys() - after.keys()
    extra = after.keys() - before.keys()
    changed = [key for key in before.keys() & after.keys() if before[key] != after[key]]
    return {"match": marker == other and not (missing or extra or changed),
            "sourceSnapshot": marker, "targetSnapshot": other,
            "sourceCases": len({key[0] for key in before}), "sourceDocuments": len(before),
            "missing": len(missing), "extra": len(extra), "changed": len(changed),
            "sourceReceiptSha256": hashlib.sha256(source.read_bytes()).hexdigest(),
            "targetReceiptSha256": hashlib.sha256(target.read_bytes()).hexdigest()}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("target", type=Path)
    args = parser.parse_args()
    result = compare(args.source, args.target)
    print(json.dumps(result, indent=2))
    raise SystemExit(0 if result["match"] else 1)
