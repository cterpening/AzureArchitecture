"""Evaluate the policy definition and its sole resource-group-scoped assignment."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUBSCRIPTION = "00000000-0000-0000-0000-000000000001"


def validate(cli):
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        shutil.copy(ROOT / "main.bicep", work)
        shutil.copytree(ROOT / "modules", work / "modules")
        for env, suffix in (("dev", "test42"), ("prod", "prod17")):
            case = work / "case.bicepparam"
            case.write_text(f"using './main.bicep'\nparam projectName = 'directory'\nparam environment = '{env}'\n"
                            f"param resourceSuffix = '{suffix}'\n", encoding="utf-8")
            subprocess.run([cli, "snapshot", str(case), "--mode", "overwrite", "--subscription-id", SUBSCRIPTION,
                            "--location", "eastus"], check=True)
            snapshot = json.loads(case.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snapshot["diagnostics"], snapshot["diagnostics"]
            resources = snapshot["predictedResources"]
            definition, = [r for r in resources if r["type"] == "Microsoft.Authorization/policyDefinitions"]
            assignment, = [r for r in resources if r["type"] == "Microsoft.Authorization/policyAssignments"]
            group, = [r for r in resources if r["type"] == "Microsoft.Resources/resourceGroups"]
            subscription_id = f"/subscriptions/{SUBSCRIPTION}"
            group_id = f"{subscription_id}/resourceGroups/rg-directory-{env}-{suffix}"
            definition_id = f"{subscription_id}/providers/Microsoft.Authorization/policyDefinitions/require-environment-tag-{suffix}"
            assignment_id = f"{group_id}/providers/Microsoft.Authorization/policyAssignments/require-env-tag-{suffix}"
            assert group["id"].lower() == group_id.lower()
            assert definition["id"].lower() == definition_id.lower()
            assert assignment["id"].lower() == assignment_id.lower(), assignment["id"]
            assert assignment["properties"]["policyDefinitionId"].lower() == definition_id.lower()
            assert definition["properties"]["mode"] == "Indexed"
            assert definition["properties"]["policyRule"] == {
                "if": {"field": "tags['Environment']", "exists": "false"}, "then": {"effect": "Deny"}
            }
    print("Both evaluated deployments contain one Environment-tag definition and one assignment scoped to the intended resource group.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    validate(parser.parse_args().bicep)
