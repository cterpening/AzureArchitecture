"""Measure a licensed SAS Grid worker with shared ANF SASDATA and local SASWORK."""
import argparse
import csv
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import time
import uuid

HERE = Path(__file__).resolve().parent


def mount(path):
    result = subprocess.run(["findmnt", "--json", "--target", str(path), "--output", "TARGET,SOURCE,FSTYPE,OPTIONS"],
                            check=True, text=True, capture_output=True)
    rows = json.loads(result.stdout)["filesystems"]
    if len(rows) != 1:
        raise ValueError("Identify a single active mount.")
    return rows[0]


def placement(data, scratch, export, device, boot):
    if data["source"] != export or data["fstype"] not in {"nfs", "nfs4"} or "vers=3" not in data["options"].split(","):
        raise ValueError("SASDATA must use the supplied ANF NFSv3 export.")
    if (scratch["source"] != device or not device.startswith("/dev/") or device == boot["source"]
            or scratch["target"] == "/" or scratch["fstype"] not in {"xfs", "ext4"}):
        raise ValueError("SASWORK must use the identified dedicated local block filesystem.")
    if any("rw" not in fs["options"].split(",") for fs in (data, scratch)):
        raise ValueError("Both filesystems must be writable.")


def expected(rows):
    totals = {group: [0, 0] for group in range(32)}
    for obs in range(1, rows + 1):
        group = totals[obs % 32]
        group[0] += 1
        group[1] += obs % 997
    return totals


def check(report, grouped, rows, dataset_bytes, scratch):
    fields = dict(line.split("=", 1) for line in report.splitlines())
    if not re.match(r"^9\.04\.01M8(?:P|$)", fields["release"]):
        raise ValueError("This acceptance profile requires SAS 9.4M8.")
    actual = {}
    for row in csv.reader(grouped.splitlines()):
        group, count, total = map(int, row)
        if group in actual:
            raise ValueError("Duplicate SAS summary group.")
        actual[group] = [count, total]
    if actual != expected(rows) or int(fields["observations"]) != rows or int(fields["total"]) != sum(v[1] for v in actual.values()):
        raise ValueError("SAS summary differs from the independent reference.")
    work = Path(fields["work_path"].strip()).resolve()
    if scratch.resolve() not in work.parents or dataset_bytes <= 0:
        raise ValueError("The SAS process must allocate its WORK library below the private scratch directory.")
    seconds = {key: float(fields[key]) for key in ("write_seconds", "scan_seconds")}
    if not all(0 < elapsed < float("inf") for elapsed in seconds.values()):
        raise ValueError("Use more rows for measurable write and scan times.")
    mib = dataset_bytes / 1048576
    return {**seconds, "release": fields["release"], "rows": rows, "groups": len(actual),
            "total": int(fields["total"]), "sas7bdat_bytes": dataset_bytes,
            "write_mib_per_second": mib / seconds["write_seconds"], "scan_mib_per_second": mib / seconds["scan_seconds"]}


def run(args):
    if not 10000 <= args.rows <= 100000000:
        raise ValueError("Select between 10,000 and 100,000,000 rows.")
    data, scratch = args.data.resolve(strict=True), args.scratch.resolve(strict=True)
    if not all(re.fullmatch(r"/[A-Za-z0-9_./-]+", str(p)) for p in (data, scratch)):
        raise ValueError("Use absolute Linux paths without SAS quoting or macro characters.")
    mounts = [mount(p) for p in (data, scratch, "/")]
    placement(*mounts[:2], args.export, args.device, mounts[2])
    name = "sas-pilot-" + uuid.uuid4().hex
    shared, local = data / name, scratch / name
    shared.mkdir(mode=0o700)
    local.mkdir(mode=0o700)
    env = {**os.environ, "SAS_PILOT_DATA": str(shared), "SAS_PILOT_REPORT": str(local / "metrics.txt"),
           "SAS_PILOT_GROUPS": str(local / "groups.csv"), "SAS_PILOT_ROWS": str(args.rows)}
    started = time.monotonic()
    subprocess.run([args.sas, "-nodms", "-noterminal", "-sysin", str(HERE / "survey.sas"), "-work", str(local),
                    "-log", str(local / "survey.log"), "-print", str(local / "output.lst")], env=env, check=True)
    elapsed = time.monotonic() - started
    result = check((local / "metrics.txt").read_text(), (local / "groups.csv").read_text(), args.rows,
                   (shared / "survey.sas7bdat").stat().st_size, local)
    result.update(elapsed_seconds=elapsed, worker=socket.gethostname(), data_export=args.export, scratch_device=args.device,
                  run=name, data_path=str(shared), scratch_path=str(local))
    with (shared / "receipt.json").open("x", encoding="utf-8") as out:
        json.dump(result, out, indent=2)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, required=True)
    parser.add_argument("--scratch", type=Path, required=True)
    parser.add_argument("--export", required=True)
    parser.add_argument("--device", required=True)
    parser.add_argument("--rows", type=int, default=2000000)
    parser.add_argument("--sas", default="sas")
    run(parser.parse_args())
