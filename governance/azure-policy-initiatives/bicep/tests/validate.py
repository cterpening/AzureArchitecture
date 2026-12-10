"""Evaluate the actual subscription entrypoint with the pilot off, in audit, and enforcing."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SUB = "11111111-1111-1111-1111-111111111111"
SCOPE = f"/subscriptions/{SUB}/resourceGroups/rg-pilot/providers/Microsoft.Authorization"
TAG_CONTRIBUTOR = "4a9ae827-6dc8-4573-8ac7-8239d42aa03f"


def check(cli):
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        for source in ROOT.glob("*.bicep"):
            shutil.copy(source, directory)
        for mode in ("off", "audit", "enforce"):
            params = directory / f"{mode}.bicepparam"
            text = "using './main.bicep'\n"
            if mode != "off":
                mode_field = ", mode: 'enforce'" if mode == "enforce" else ""
                text += f"param tagInheritance = {{ resourceGroupName: 'rg-pilot', tagName: 'CostCenter'{mode_field} }}\n"
            params.write_text(text, encoding="utf-8")
            subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite",
                            "--subscription-id", SUB, "--location", "eastus2"], check=True)
            plan = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not plan["diagnostics"], plan["diagnostics"]
            resources = plan["predictedResources"]
            assert all("remediations" not in item["type"].lower() for item in resources)
            assignments = [item for item in resources if item["type"].endswith("/policyAssignments")]
            grants = [item for item in resources if item["type"].endswith("/roleAssignments")]
            assert len(assignments) == (0 if mode == "off" else 1)
            assert len(grants) == (1 if mode == "enforce" else 0)
            if assignments:
                assignment, = assignments
                assert assignment["id"] == f"{SCOPE}/policyAssignments/caf-inherit-tag"
                assert assignment["identity"]["type"] == "SystemAssigned"
                properties = assignment["properties"]
                assert properties["parameters"] == {"tagName": {"value": "CostCenter"}}
                assert properties["policyDefinitionId"] == "/providers/Microsoft.Authorization/policyDefinitions/ea3f2387-9b95-492a-a190-fcdc54f7b070"
                assert properties["enforcementMode"] == ("Default" if mode == "enforce" else "DoNotEnforce")
            if grants:
                grant, = grants
                assert grant["id"].startswith(f"{SCOPE}/roleAssignments/")
                assert assignment["id"] in grant["properties"]["principalId"]
                assert grant["properties"]["roleDefinitionId"] == f"/subscriptions/{SUB}/providers/Microsoft.Authorization/roleDefinitions/{TAG_CONTRIBUTOR}"
    print("Verified off, audit and enforcement, single-group scope and Tag Contributor.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    check(parser.parse_args().bicep)
