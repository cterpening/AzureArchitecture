"""Enable or register HANA system replication on the selected local SAP host."""

import argparse
import getpass
import json
from pathlib import Path
import socket
import subprocess
from render_cluster import checked_inventory


def commands(data, host, action):
    expected = data["nodes"][0 if action == "enable-primary" else 1]["hostname"]
    if host.lower() != expected.lower():
        raise ValueError(f"Run {action} on {expected}.")
    sid, number = data["sid"], data["instance"]
    directory = Path("/usr/sap") / sid / ("HDB" + number)
    tool = str(directory / "exe" / "hdbnsutil")
    if action == "enable-primary":
        return [[tool, "-sr_enable", "--name=PRIMARY"], [tool, "-sr_state"]]
    return [
        [str(directory / "HDB"), "stop"],
        [
            tool,
            "-sr_register",
            "--name=SECONDARY",
            "--remoteHost=" + data["nodes"][0]["hostname"],
            "--remoteInstance=" + number,
            "--replicationMode=sync",
            "--operationMode=logreplay",
        ],
        [str(directory / "HDB"), "start"],
        [tool, "-sr_state"],
    ]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("enable-primary", "register-secondary"))
    parser.add_argument("--outputs", type=Path, required=True)
    parser.add_argument(
        "--execute",
        action="store_true",
        help="Run on the matching licensed host as <sid>adm.",
    )
    args = parser.parse_args()
    inventory = checked_inventory(
        json.loads(args.outputs.read_text(encoding="utf-8-sig"))
    )
    idx = 0 if args.action == "enable-primary" else 1
    hostname = (
        socket.gethostname().split(".")[0]
        if args.execute
        else inventory["nodes"][idx]["hostname"]
    )
    steps = commands(inventory, hostname, args.action)
    if args.execute and getpass.getuser() != inventory["sid"].lower() + "adm":
        parser.error("Use the HANA instance administrator account.")
    for step in steps:
        print(" ".join(step), flush=True)
        if args.execute:
            subprocess.run(step, check=True)
