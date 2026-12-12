"""Check the licensed primary's HANA service replication, SQL path and four managed-disk mount points."""

import argparse
import os
from pathlib import Path
import re
import subprocess


def execute(args, allowed=(0,)):
    result = subprocess.run(args, capture_output=True, text=True)
    if result.returncode not in allowed:
        raise RuntimeError(
            f"{args[0]} returned {result.returncode}: {result.stderr.strip()}"
        )
    return result.stdout


def check(sql, userstore, settings):
    disks = {}
    for path in ("/hana/data", "/hana/log", "/hana/shared", "/hana/backup"):
        row = (
            execute(
                [
                    "findmnt",
                    "--noheadings",
                    "--target",
                    path,
                    "--output",
                    "TARGET,FSTYPE,SOURCE",
                ]
            )
            .strip()
            .split()
        )
        if len(row) != 3 or os.path.realpath(row[0]) != path or row[1] != "xfs":
            raise RuntimeError(f"{path} must be a dedicated XFS mount.")
        disks[path] = os.path.realpath(row[2])
    if len(set(disks.values())) != 4:
        raise RuntimeError(
            "Use independent device sets for data, log, shared and backup."
        )
    status = execute([str(settings), "systemReplicationStatus.py"], (0, 15))
    if not re.search(r"(?im)overall system replication status\s*:\s*ACTIVE\b", status):
        raise RuntimeError("HANA has not confirmed active system replication.")
    result = execute(
        [
            str(sql),
            "-U",
            userstore,
            "-A",
            "-x",
            "SELECT 'HANA_WRITE_ENDPOINT_READY' FROM DUMMY",
        ]
    )
    if "HANA_WRITE_ENDPOINT_READY" not in result:
        raise RuntimeError(
            "The primary SQL endpoint did not return the expected value."
        )
    print(
        "Dedicated mounts, active HANA system replication and the secure-store SQL connection passed."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--hdbsql", type=Path, required=True)
    parser.add_argument(
        "--userstore-key",
        required=True,
        help="A preconfigured HANA client key for the ILB endpoint.",
    )
    parser.add_argument("--hdb-settings", type=Path, required=True)
    args = parser.parse_args()
    check(args.hdbsql, args.userstore_key, args.hdb_settings)
