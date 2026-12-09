"""Run a starter's native mock tests and verify settings inside pinned AVM modules."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def inspect_plan(changes, expected, case):
    resources = {row["address"]: row["change"]["after"] for row in changes if row["mode"] == "managed"}
    for address, fields in expected.items():
        if address not in resources or resources[address] is None:
            raise ValueError(f"{case}: missing planned resource {address}")
        for path, wanted in fields.items():
            value = resources[address]
            for key in path.split("."):
                try:
                    value = value[int(key)] if isinstance(value, list) else value[key]
                except (KeyError, TypeError, IndexError, ValueError):
                    raise ValueError(f"{case}: unknown or missing {address} {path}") from None
            if value != wanted or type(value) != type(wanted):
                raise ValueError(f"{case}: {address} {path} differs from its expected value")


def check(root, binary):
    expected = json.loads((root / "tests/expected-plans.json").read_text(encoding="utf-8"))
    if not expected or any(not rows or not all(rows.values()) for rows in expected.values()):
        raise ValueError("Provide at least one expected resource property in each case")
    seen = set()
    # Verbose plan events include provider schemas and can be large. Stream them from
    # an anonymous temporary file so re-running a starter leaves its directory clean.
    with tempfile.TemporaryFile(mode="w+b") as events:
        result = subprocess.run([binary, "test", "-json", "-verbose"], cwd=root, stdout=events)
        events.seek(0)
        for line in events:
            event = json.loads(line)
            if "diagnostic" in event and event["diagnostic"].get("severity") == "error":
                print(event["diagnostic"]["summary"], event["diagnostic"]["detail"])
            if "test_plan" in event:
                case = event["@testrun"]
                seen.add(case)
                for selector in ("*", case):
                    inspect_plan(event["test_plan"]["resource_changes"], expected.get(selector, {}), case)
        result.check_returncode()
    missing = set(expected) - {"*"} - seen
    if missing or not seen:
        raise ValueError(f"Expected test plans were missing: {sorted(missing)}")
    print(f"Verified module settings across {len(seen)} mock plan scenarios.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--terraform", default="terraform")
    args = parser.parse_args()
    check(args.root, args.terraform)
