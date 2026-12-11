"""Print reviewed fstab lines or verify the actual Oracle VM mounts and POSIX writes."""
import argparse
import ipaddress
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

MOUNTS = {"ora-data1": "/oradata", "ora-log": "/oraredo", "ora-log-mirror": "/oramirror", "ora-backup": "/orafra"}
OPTIONS = "rw,vers=3,proto=tcp,rsize=262144,wsize=262144,hard,timeo=600,noatime,_netdev"

def layout(sid, endpoints):
    if not re.fullmatch("[A-Za-z][A-Za-z0-9]{2,7}", sid):
        raise ValueError("Supply the deployed Oracle SID.")
    if endpoints.keys() != MOUNTS.keys():
        raise ValueError("Provide the actual mount IP for all four volume specifications.")
    return {Path(root) / sid.upper(): f"{ipaddress.IPv4Address(endpoints[spec])}:/{sid.lower()}-{spec}"
            for spec, root in MOUNTS.items()}

def verify_mount(mount, source, record):
    required = {"rw", "vers=3", "proto=tcp", "hard"}
    if (record["target"] != str(mount) or record["source"] != source or record["fstype"] != "nfs" or
            not required <= set(record["options"].split(","))):
        raise ValueError(f"{mount}: expected a hard, read-write NFSv3 TCP mount from {source}")

def write_probe(directory):
    payload = os.urandom(256)
    with tempfile.TemporaryFile(dir=directory) as handle:
        handle.write(payload)
        handle.flush()
        os.fsync(handle.fileno())
        handle.seek(0)
        if handle.read() != payload:
            raise OSError(f"Readback failed in {directory}")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sid")
    parser.add_argument("endpoints", type=Path, help="JSON mapping from volume specification to its actual mount IPv4 address.")
    parser.add_argument("--verify", action="store_true", help="Check findmnt and read/write a temporary file in each database directory.")
    args = parser.parse_args()
    mounts = layout(args.sid, json.loads(args.endpoints.read_text(encoding="utf-8")))
    if args.verify and (os.name != "posix" or os.geteuid() == 0):
        parser.error("Run --verify on the Linux database VM as the Oracle software owner.")
    for mount, source in mounts.items():
        if not args.verify:
            print(f"{source} {mount} nfs {OPTIONS} 0 0")
            continue
        result = subprocess.run(["findmnt", "--json", "--mountpoint", str(mount), "--output", "TARGET,SOURCE,FSTYPE,OPTIONS"],
                                check=True, capture_output=True, text=True)
        record, = json.loads(result.stdout)["filesystems"]
        verify_mount(mount, source, record)
        write_probe(mount / "dbfiles")
        print(f"Verified {mount} and access to dbfiles")

if __name__ == "__main__":
    main()
