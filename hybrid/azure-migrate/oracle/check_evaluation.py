"""Validate a ZDM 26.1 logical offline evaluation receipt for the selected response file."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import shlex
import subprocess


def command(options, response):
    # Pass the response file to the release-specific CLI. It prompts for credentials on its terminal.
    args = [
        options.cli,
        "migrate",
        "database",
        "-rsp",
        str(response.resolve()),
        "-sourcenode",
        options.source_node,
        "-sourcesid",
        options.source_sid,
        "-srcauth",
        "zdmauth",
        "-srcarg1",
        "user:" + options.source_user,
        "-srcarg2",
        "identity_file:" + str(options.source_key),
        "-srcarg3",
        "sudo_location:/usr/bin/sudo",
        "-targetnode",
        options.target_node,
        "-tgtauth",
        "zdmauth",
        "-tgtarg1",
        "user:" + options.target_user,
        "-tgtarg2",
        "identity_file:" + str(options.target_key),
        "-tgtarg3",
        "sudo_location:/usr/bin/sudo",
        "-eval",
    ]
    return args


def report(text, job_id, response):
    def field(name):
        match = re.search(
            r"^\s*" + re.escape(name) + r":\s*(.+?)\s*$",
            text,
            re.MULTILINE | re.IGNORECASE,
        )
        if not match:
            raise ValueError("Missing ZDM field " + name)
        return match[1].strip().strip('"')

    if (
        field("Job ID") != str(job_id)
        or field("Job Type").upper() != "EVAL"
        or field("Current status").upper() != "SUCCEEDED"
    ):
        raise ValueError("The selected evaluation job must have succeeded.")
    args = shlex.split(field("Scheduled job command"))
    if (
        "-eval" not in args
        or "-rsp" not in args
        or args.index("-rsp") + 1 >= len(args)
        or Path(args[args.index("-rsp") + 1]).resolve() != response.resolve()
    ):
        raise ValueError(
            "Job command does not identify this evaluation and response file."
        )
    phases = dict(
        re.findall(r"^\s*(ZDM_[A-Z0-9_]+)\s+\.+\s+([A-Z_]+)\s*$", text, re.MULTILINE)
    )
    required = {
        "ZDM_VALIDATE_SRC",
        "ZDM_VALIDATE_TGT",
        "ZDM_PRE_MIGRATION_ADVISOR",
        "ZDM_VALIDATE_DATAPUMP_SETTINGS_SRC",
        "ZDM_VALIDATE_DATAPUMP_SETTINGS_TGT",
    }
    if (
        not required <= phases.keys()
        or any(phases[p] != "COMPLETED" for p in required)
        or any(
            state in {"FAILED", "ABORTED", "TERMINATED", "EXECUTING", "PAUSED"}
            for state in phases.values()
        )
    ):
        raise ValueError(
            "Logical offline evaluation phases are missing or unsuccessful."
        )
    return {
        "evaluation_profile": "ZDM 26.1 logical offline",
        "method": "logical offline",
        "job_id": job_id,
        "response_sha256": hashlib.sha256(response.read_bytes()).hexdigest(),
        "status": "SUCCEEDED",
        "phases": phases,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", default="zdmcli")
    parser.add_argument("--response", type=Path, required=True)
    sub = parser.add_subparsers(dest="action", required=True)
    start = sub.add_parser("evaluate")
    for name in (
        "source-node",
        "source-sid",
        "source-user",
        "target-node",
        "target-user",
    ):
        start.add_argument("--" + name, required=True)
    for name in ("source-key", "target-key"):
        start.add_argument("--" + name, type=Path, required=True)
    read = sub.add_parser("check")
    read.add_argument("--job", type=int, required=True)
    read.add_argument(
        "--response-sha256",
        required=True,
        help="The digest that was recorded at submission.",
    )
    args = parser.parse_args()
    digest = hashlib.sha256(args.response.read_bytes()).hexdigest()
    if args.action == "evaluate":
        print("Evaluation response SHA-256", digest, flush=True)
        subprocess.run(command(args, args.response), check=True)
    else:
        if digest != args.response_sha256:
            raise ValueError("The response file changed after evaluation submission.")
        query = subprocess.run(
            [args.cli, "query", "job", "-jobid", str(args.job)],
            capture_output=True,
            text=True,
            check=True,
        )
        print(json.dumps(report(query.stdout, args.job, args.response), indent=2))


if __name__ == "__main__":
    main()
