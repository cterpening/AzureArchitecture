"""Evaluate both approved modes against the pinned Bicep AVM and native Terraform plans."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CONTRIBUTOR = "b24988ac-6180-42a0-ab88-20f7382dd24c"


def run(bicep, terraform):
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        for template in (ROOT / "bicep").glob("*.bicep"):
            shutil.copy(template, work)
        for key in ("app-test", "app-prod"):
            args = [sys.executable, str(ROOT / "request.py"), "--catalog", str(ROOT / "fixtures/approved"),
                    "--policy", str(ROOT / "platform-policy.json"), "--request", key]
            tfvars = work / "plan.tfvars.json"
            tfvars.write_bytes(subprocess.check_output(args + ["--format", "terraform"]))
            subprocess.run([terraform, f"-chdir={ROOT / 'terraform'}", "test", f"-var-file={tfvars}"], check=True)

            values = json.loads(subprocess.check_output(args + ["--format", "bicep"]))["parameters"]["request"]["value"]
            (work / "request.json").write_text(json.dumps(values))
            param = work / "request.bicepparam"
            param.write_text("using './main.bicep'\nparam request = loadJsonContent('./request.json')\n")
            subprocess.run([bicep, "snapshot", str(param), "--mode", "overwrite", "--management-group-id",
                            values["managementGroup"], "--location", values["location"],
                            "--tenant-id", "00000000-0000-4000-8000-000000000003"], check=True)
            snapshot = json.loads(param.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snapshot["diagnostics"], snapshot["diagnostics"]
            resources = snapshot["predictedResources"]
            by_type = {r["type"]: r for r in resources}
            is_new = values["mode"] == "create"
            assert len(resources) == len(by_type) == (6 if is_new else 5)
            alias = by_type.get("Microsoft.Subscription/aliases")
            assert bool(alias) == is_new
            if alias:
                assert alias["properties"]["billingScope"] == values["billingScope"]
                assert alias["name"] == values["alias"]
            placement = by_type["Microsoft.Management/managementGroups/subscriptions"]
            assert values["managementGroup"] in placement["id"]
            if not is_new:
                assert placement["id"].endswith("/subscriptions/" + values["subscriptionId"])
            tags = by_type["Microsoft.Resources/tags"]["properties"]["tags"]
            assert "union(" in tags and all(value in tags for value in values["tags"].values())
            budget = by_type["Microsoft.Consumption/budgets"]["properties"]
            assert (budget["amount"], budget["timeGrain"], budget["timePeriod"]["startDate"]) == (
                values["budgetAmount"], "Monthly", values["budgetStart"])
            alert, = budget["notifications"].values()
            assert alert["threshold"] == 80 and alert["contactEmails"] == [values["budgetEmail"]]
            group = by_type["Microsoft.Resources/resourceGroups"]
            role = by_type["Microsoft.Authorization/roleAssignments"]
            assert group["name"] == f"rg-{values['alias']}-app" and group["tags"] == values["tags"]
            assert group["name"] in role["id"] and role["properties"]["principalId"] == values["appGroupId"]
            assert role["properties"]["principalType"] == "Group"
            assert CONTRIBUTOR in role["properties"]["roleDefinitionId"]
    print("Create and adopt Terraform plans and Bicep snapshots passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--terraform", default="terraform")
    args = parser.parse_args()
    run(args.bicep, args.terraform)
