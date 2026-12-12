"""Read-only checks on a licensed SAP host. Run each subcommand as the appropriate SAP administrator."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess


def output(argv, expected=(0,)):
    run = subprocess.run(argv, capture_output=True, text=True)
    if run.returncode not in expected:
        raise RuntimeError(f"{argv[0]} returned {run.returncode}: {run.stderr.strip()}")
    return run.stdout


def verify_services(instance, processes):
    result = output(["/usr/sap/hostctrl/exe/sapcontrol", "-nr", instance, "-function", "GetProcessList"], (0, 3))
    fields = [line.split(",") for line in result.splitlines()]
    for expected in processes:
        if not any(len(row) >= 3 and row[0].strip() == expected and row[2].strip() == "GREEN" for row in fields):
            raise RuntimeError(f"{expected} is missing or unhealthy on instance {instance}")


def verify_hana(binary, role, peer):
    state = output([str(binary), "-sr_state"])
    mode = re.search(r"(?im)^\s*mode:\s*(\S+)", state)
    valid_modes = {"primary"} if role == "primary" else {"sync", "syncmem", "async"}
    if (not mode or mode[1].lower() not in valid_modes
            or not re.search(r"(?im)^\s*online:\s*true\s*$", state)
            or not re.search(r"(?i)(?<![\w-])" + re.escape(peer) + r"(?![\w-])", state)):
        raise RuntimeError(f"HANA replication state does not show an online {role} and the configured peer.")


def verify_share(root, filename, expected):
    root = root.resolve(strict=True)
    mount = output(["findmnt", "-n", "-T", str(root), "-o", "TARGET,FSTYPE,OPTIONS"]).strip().split()
    if (len(mount) != 3 or Path(mount[0]).resolve() != root or mount[1] not in ("nfs4", "nfs")
            or "vers=4.1" not in mount[2].split(",")):
        raise RuntimeError("The SAP mount point must be a dedicated NFSv4.1 mount.")
    path = (root / filename).resolve(strict=True)
    if root not in path.parents:
        raise ValueError("The recovery canary must be inside the selected export.")
    checksum = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            checksum.update(chunk)
    if checksum.hexdigest() != expected.lower():
        raise RuntimeError("The regional canary does not match the accepted source checkpoint.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="check", required=True)
    services = commands.add_parser("processes")
    services.add_argument("--instance", required=True)
    services.add_argument("--process", action="append", required=True)
    hana = commands.add_parser("hana")
    hana.add_argument("--hdbnsutil", type=Path, required=True)
    hana.add_argument("--role", choices=("primary", "secondary"), required=True)
    hana.add_argument("--peer", required=True)
    share = commands.add_parser("share")
    share.add_argument("--mount", type=Path, required=True)
    share.add_argument("--file", required=True)
    share.add_argument("--sha256", required=True)
    args = parser.parse_args()
    if args.check == "processes":
        verify_services(args.instance, args.process)
    elif args.check == "hana":
        verify_hana(args.hdbnsutil, args.role, args.peer)
    else:
        verify_share(args.mount, args.file, args.sha256)
    print(f"{os.uname().nodename}: {args.check} passed")
