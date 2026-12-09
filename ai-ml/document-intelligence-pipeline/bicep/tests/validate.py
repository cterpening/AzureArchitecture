"""Check the document services, private containers, managed identities, monitoring and optional model deployment."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

from mail_checks import check_mail

ROOT = Path(__file__).resolve().parents[1]
SUBSCRIPTION = "00000000-0000-0000-0000-000000000001"


def snapshot(cli, work, inputs, entry="main.bicep"):
    params = work / "case.bicepparam"
    params.write_text(f"using './{entry}'\n" + inputs, encoding="utf-8")
    subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                    "--resource-group", "rg-local", "--subscription-id", SUBSCRIPTION], check=True)
    result = json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))
    assert not result["diagnostics"], result["diagnostics"]
    return result["predictedResources"]


def verify(cli, work):
    defaults = snapshot(cli, work, "")
    accounts = {r["kind"]: r for r in defaults if r["type"] == "Microsoft.CognitiveServices/accounts"}
    assert set(accounts) == {"FormRecognizer", "OpenAI"}
    assert accounts["FormRecognizer"]["location"] == "eastus2" and accounts["OpenAI"]["location"] == "eastus"
    for account in accounts.values():
        assert account["identity"]["type"] == "SystemAssigned" and account["properties"]["customSubDomainName"] == account["name"]
    storage, = [r for r in defaults if r["type"] == "Microsoft.Storage/storageAccounts"]
    assert not storage["properties"]["allowBlobPublicAccess"] and storage["properties"]["minimumTlsVersion"] == "TLS1_2"
    containers = {r["name"].split("/")[-1]: r["properties"]["publicAccess"] for r in defaults if r["type"].endswith("/containers")}
    assert containers == {"documents": "None", "results": "None"}
    search, = [r for r in defaults if r["type"] == "Microsoft.Search/searchServices"]
    readers = [r for r in defaults if r["type"] == "Microsoft.Authorization/roleAssignments"]
    assert len(readers) == 2
    for source in (accounts["FormRecognizer"], search):
        grant, = [r for r in readers if source["id"] in r["properties"]["principalId"]]
        assert grant["id"].startswith(storage["id"] + "/providers/")
        assert grant["properties"]["roleDefinitionId"].endswith("/2a2b9908-6ea1-4ae2-8e65-a410df84e7d1")
    workspace, = [r for r in defaults if r["type"] == "Microsoft.OperationalInsights/workspaces"]
    diagnostics = [r for r in defaults if r["type"] == "Microsoft.Insights/diagnosticSettings"]
    assert len(diagnostics) == 3
    for service in (*accounts.values(), search):
        setting, = [r for r in diagnostics if r["id"].startswith(service["id"] + "/providers/")]
        assert setting["properties"]["workspaceId"] == workspace["id"]
    assert not any(r["type"].endswith("/deployments") for r in defaults)
    options = snapshot(cli, work, """param deployModel = true
param modelCapacity = 10
param enableMonitoring = false
param vaultOfficerType = 'ServicePrincipal'
param vaultOfficerObjectId = '00000000-0000-0000-0000-000000000002'""")
    model, = [r for r in options if r["type"].endswith("/deployments")]
    assert model["id"].startswith(accounts["OpenAI"]["id"] + "/deployments/")
    assert model["sku"] == {"name": "Standard", "capacity": 10}
    assert model["properties"]["model"] == {"format": "OpenAI", "name": "gpt-4o", "version": "2024-11-20"}
    officer, = [r for r in options if r["type"].endswith("/roleAssignments") and "/Microsoft.KeyVault/vaults/" in r["id"]]
    assert officer["properties"]["roleDefinitionId"].endswith("/b86a8fe4-44ce-4948-aee5-eccb2c155cd7")
    assert officer["properties"]["principalType"] == "ServicePrincipal"
    assert not any(r["type"] in {"Microsoft.Insights/diagnosticSettings", "Microsoft.OperationalInsights/workspaces"} for r in options)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as directory:
        work = Path(directory) / "bicep"
        work.mkdir()
        shutil.copytree(ROOT.parent / "workflows", work.parent / "workflows")
        shutil.copyfile(ROOT / "mail-forms.bicep", work / "mail-forms.bicep")
        shutil.copyfile(ROOT / "main.bicep", work / "main.bicep")
        verify(cli, work)
        check_mail(cli, work, snapshot)
    print("Bicep deployment contract passed.")


if __name__ == "__main__":
    main()
