"""Check FHIR names, audience, export destination and role scope in ARM output."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


def check(cli, work, project, suffix):
    params = work / "case.bicepparam"
    params.write_text(
        f"using './main.bicep'\nparam projectName = '{project}'\nparam resourceSuffix = '{suffix}'\n",
        encoding="utf-8",
    )
    subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "rg-health",
                    "--location", "eastus2", "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
    snapshot = json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))
    assert not snapshot["diagnostics"], snapshot["diagnostics"]
    resources = {r["type"].lower(): r for r in snapshot["predictedResources"]}
    workspace = resources["microsoft.healthcareapis/workspaces"]
    fhir = resources["microsoft.healthcareapis/workspaces/fhirservices"]
    storage = resources["microsoft.storage/storageaccounts"]
    dicom = resources["microsoft.healthcareapis/workspaces/dicomservices"]
    vault = resources["microsoft.keyvault/vaults"]
    for resource in (workspace, fhir, storage, dicom, vault):
        assert len(resource["name"].split("/")[-1]) <= 24, resource["name"]
    if project == "clinic":
        assert workspace["name"] == "hdwsclinicdevabc123"
    props = fhir["properties"]
    assert props["authenticationConfiguration"]["audience"] == (
        f"https://{workspace['name']}-{fhir['name'].split('/')[-1]}.fhir.azurehealthcareapis.com")
    assert props["exportConfiguration"]["storageAccountName"] == storage["name"]
    grant = resources["microsoft.authorization/roleassignments"]
    assert grant["id"].startswith(storage["id"] + "/providers/Microsoft.Authorization/roleAssignments/")
    assert grant["properties"]["roleDefinitionId"].endswith("/ba92f5b4-2d11-453d-a403-e96b0029c9fe")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        shutil.copy(Path(__file__).resolve().parents[1] / "main.bicep", work)
        check(cli, work, "clinic", "abc123")
        check(cli, work, "abcdefghijkl", "abcdefghijklm")
    print("Two FHIR configuration snapshots passed.")
