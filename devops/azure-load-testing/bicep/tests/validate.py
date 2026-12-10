"""Evaluate the native default and the optional report container without Azure."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


STARTER = Path(__file__).resolve().parents[2]


def validate(bicep):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        template = root / "bicep"
        template.mkdir()
        shutil.copy(STARTER / "bicep/main.bicep", template)
        (root / "terraform").mkdir()
        shutil.copy(STARTER / "terraform/capacity-profile.json", root / "terraform")
        for enabled in (False, True):
            params = template / "run.bicepparam"
            params.write_text(
                "using './main.bicep'\nparam projectName = 'capacity'\nparam environment = 'dev'\n"
                "param owner = 'sre'\nparam costCenter = 'lab'\n"
                "param deployingPrincipalId = '00000000-0000-4000-8000-000000000002'\n"
                + ("param enableCapacityReports = true\n" if enabled else ""),
                encoding="utf-8",
            )
            subprocess.run([bicep, "snapshot", str(params), "--mode", "overwrite",
                            "--subscription-id", "00000000-0000-4000-8000-000000000001",
                            "--resource-group", "rg-capacity"], check=True)
            plan = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not plan["diagnostics"], plan["diagnostics"]
            containers = {r["id"].rsplit("/", 1)[1]: r for r in plan["predictedResources"]
                          if r["type"].lower().endswith("/blobservices/containers")}
            expected = {"test-scripts", "capacity-reports"} if enabled else {"test-scripts"}
            assert containers.keys() == expected, containers
            if enabled:
                props = containers["capacity-reports"]["properties"]
                assert props["publicAccess"] == "None"
                assert props["metadata"]["profile"] == "product-lookup-v1"
    print("Passed default and private capacity report deployments in Bicep snapshots.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    validate(parser.parse_args().bicep)
