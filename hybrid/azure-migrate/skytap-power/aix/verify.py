"""Reconcile the restored AIX application's binary, input, output and OS level."""
import argparse
from hashlib import sha256
import json
from pathlib import Path


def reconcile(source, target):
    checks = ["oslevel.txt", "program.sha256", "data.sha256", "application.txt"]
    digests = {}
    for name in checks:
        expected, observed = (folder.joinpath(name).read_bytes().strip() for folder in (source, target))
        if not expected or expected != observed:
            raise ValueError("Restored AIX evidence differs: " + name)
        digests[name] = sha256(observed).hexdigest()
    for folder in (source, target):
        for name in ("partition.txt", "physical-volumes.txt", "volume-groups.txt", "filesystems.txt", "rootvg-disks.txt", "rootvg-lvs.txt"):
            if not folder.joinpath(name).read_text().strip():
                raise ValueError("Missing native inventory: " + name)
    return digests


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("restored", type=Path)
    args = parser.parse_args()
    print(json.dumps(reconcile(args.source, args.restored), indent=2))
