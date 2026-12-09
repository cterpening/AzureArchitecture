"""Evaluate the tenant deployment with and without the report identity."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUBSCRIPTION = "00000000-0000-0000-0000-000000000001"
TENANT = "00000000-0000-0000-0000-000000000002"
READER = "/providers/Microsoft.Authorization/roleDefinitions/acdd72a7-3385-48ef-bd42-f606fba81ae7"


def main(bicep):
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        for template in ROOT.glob("*.bicep"):
            shutil.copy(template, directory)
        for enabled in (False, True):
            properties = {"repository": "example/private-governance", "subscriptionId": SUBSCRIPTION,
                          "resourceGroupName": "rg-test", "location": "eastus"}
            config = "\n".join(f"  {key}: '{value}'" for key, value in properties.items())
            param = directory / "scenario.bicepparam"
            param.write_text("using './main.bicep'\n" +
                             ("param governanceVisualizer = {\n" + config + "\n}\n" if enabled else ""))
            subprocess.run([bicep, "snapshot", str(param), "--mode", "overwrite", "--tenant-id", TENANT,
                            "--location", "eastus"], check=True)
            plan = json.loads(param.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not plan["diagnostics"], plan["diagnostics"]
            resources = plan["predictedResources"]
            groups = [r for r in resources if r["type"] == "Microsoft.Management/managementGroups"]
            assert len(groups) == 4
            if not enabled:
                assert len(resources) == 4
                continue
            assert len(resources) == 7
            identity, = [r for r in resources if r["type"].endswith("/userAssignedIdentities")]
            credential, = [r for r in resources if r["type"].endswith("/federatedIdentityCredentials")]
            assignment, = [r for r in resources if r["type"].endswith("/roleAssignments")]
            assert identity["id"].startswith(f"/subscriptions/{SUBSCRIPTION}/resourceGroups/rg-test/")
            assert credential["id"].startswith(identity["id"] + "/")
            assert credential["properties"] == {
                "issuer": "https://token.actions.githubusercontent.com",
                "subject": "repo:example/private-governance:environment:governance-report",
                "audiences": ["api://AzureADTokenExchange"],
            }
            assert assignment["id"].startswith("[managementGroupResourceId('mg-contoso-workloads'")
            assert assignment["properties"]["roleDefinitionId"] == READER
            assert identity["id"] in assignment["properties"]["principalId"]
    print("Default and enabled Workloads report snapshots passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
