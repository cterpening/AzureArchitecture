"""Verify the candidate, shift a dedicated blue/green Azure ML endpoint and verify its default route."""
import argparse
import json
from pathlib import Path
import subprocess
import time


EXPECTED = {"blue": {"modelVersion": "1", "predictedKw": 110.0},
            "green": {"modelVersion": "2", "predictedKw": 112.0}}


def check(probe, slot, target, attempts=1):
    for attempt in range(attempts):
        try:
            actual = probe(slot)
            if actual == EXPECTED[target]:
                return
            detail = str(actual)
        except (OSError, RuntimeError, subprocess.CalledProcessError, ValueError) as exc:
            detail = str(exc)
        if attempt + 1 < attempts:
            time.sleep(2)
    raise RuntimeError(f"Expected {target} serving {EXPECTED[target]}, observed {detail}")


def shift(current, target, probe, route):
    previous = current()
    check(probe, target, target)
    if previous == target:
        check(probe, None, target, attempts=10)
        return
    check(probe, previous, previous)
    try:
        route(target)
        check(probe, None, target, attempts=15)
    except Exception:
        route(previous)
        check(probe, None, previous, attempts=15)
        raise


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--resource-group", required=True)
    cli.add_argument("--workspace", required=True)
    cli.add_argument("--endpoint", required=True)
    cli.add_argument("--target", required=True, choices=EXPECTED)
    cli.add_argument("--request", type=Path, required=True)
    args = cli.parse_args()
    common = ["--resource-group", args.resource_group, "--workspace-name", args.workspace, "--name", args.endpoint]

    def az(action, *extra):
        return subprocess.check_output(["az", "ml", "online-endpoint", action, *common, *extra, "--only-show-errors", "-o", "json"],
                                       text=True)

    def current():
        traffic = json.loads(az("show"))["traffic"]
        active = [slot for slot, weight in traffic.items() if weight == 100]
        if len(active) != 1 or active[0] not in EXPECTED or any(key not in EXPECTED for key in traffic):
            raise ValueError(f"Expected a dedicated blue/green endpoint with one active deployment; current traffic {traffic}")
        return active[0]

    def probe(slot):
        result = json.loads(az("invoke", "--request-file", str(args.request), *(["--deployment-name", slot] if slot else [])))
        return json.loads(result) if isinstance(result, str) else result

    def route(target):
        weights = " ".join(f"{slot}={100 if slot == target else 0}" for slot in EXPECTED)
        az("update", "--traffic", weights)

    shift(current, args.target, probe, route)
    print("Verified", args.target, "through the default endpoint")


if __name__ == "__main__":
    main()
