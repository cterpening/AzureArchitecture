"""Evaluate the resource-group Bicep assignments and compare their full parameters and versions."""

import argparse
import json
from pathlib import Path
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[2] / "scripts/avm-bicep-batches"))
from check import build, snapshot


def verify(cli):
    controls = json.loads((ROOT / "controls.json").read_text())
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "template.json"
        build(cli, ROOT / "bicep/main.bicep", path)
        plan = snapshot(cli, path, {}, "baseline")
        rows = {r["name"]: r for r in plan["predictedResources"]}
        assert len(rows) == 7
        for c in controls:
            assignment = rows["baseline-" + c["key"]]
            values = assignment["properties"]
            assert "/resourceGroups/rg-avm-test/".lower() in assignment["id"].lower()
            assert values["enforcementMode"] == "DoNotEnforce"
            assert (
                values["policyDefinitionId"]
                == "/providers/Microsoft.Authorization/policyDefinitions/"
                + c["definitionId"]
            )
            assert (
                values["definitionVersion"] == c["version"]
                and values["parameters"] == c["parameters"]
            )
        enforced = snapshot(cli, path, {"enforceStorage": True}, "storage")
        blocking = {
            r["name"]
            for r in enforced["predictedResources"]
            if r["properties"]["enforcementMode"] == "Default"
        }
        assert blocking == {"baseline-network", "baseline-identity"}
        for row in enforced["predictedResources"]:
            if row["name"] in blocking:
                assert row["properties"]["parameters"]["effect"] == {"value": "Deny"}
    print("Seven resource-group policy assignments matched the reviewed definitions.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    verify(parser.parse_args().bicep)
