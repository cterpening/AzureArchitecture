"""Render both rollout states and exercise the Graph deployment and acceptance commands."""

import argparse
import json
from pathlib import Path
import runpy
import sys
import subprocess
from tempfile import TemporaryDirectory

PILOT = Path(__file__).resolve().parents[1]
REPO = PILOT.parents[2]
sys.path.insert(0, str(REPO / 'scripts/avm-bicep-batches'))
snapshot = runpy.run_path(str(REPO / "scripts/avm-bicep-batches/check.py"))["snapshot"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with TemporaryDirectory() as directory:
        output = Path(directory)
        template = output / "main.json"
        subprocess.run(
            [
                args.bicep,
                "build",
                str(PILOT / "main.bicep"),
                "--outfile",
                str(template),
            ],
            check=True,
        )
        groups = dict(
            pilotGroupId="00000000-0000-0000-0000-000000000001",
            emergencyGroupId="00000000-0000-0000-0000-000000000002",
        )
        for enforce, label in [(False, "report"), (True, "enable")]:
            result = snapshot(
                args.bicep, template, dict(**groups, enforce=enforce), label
            )
            policies = result["outputs"]["policies"]
            assert len(policies) == 4
            for item in policies:
                body = item["body"]
                assert body["state"] == (
                    "enabled" if enforce else "enabledForReportingButNotEnforced"
                )
                assert body["conditions"]["users"] == {
                    "includeGroups": [groups["pilotGroupId"]],
                    "excludeGroups": [groups["emergencyGroupId"]],
                }
            (output / (label + ".json")).write_text(json.dumps(policies))
        subprocess.run(
            [
                "pwsh",
                "-NoProfile",
                "-File",
                str(PILOT / "tests/Pilot.Tests.ps1"),
                "-Directory",
                str(output),
            ],
            check=True,
        )
    print(
        "Verified four Exchange policies, both rollout states and all three client evidence paths."
    )


if __name__ == "__main__":
    main()
