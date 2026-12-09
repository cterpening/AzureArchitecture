"""Verify the Azure Migrate project's evaluated storage and extension tag targets."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument("--bicep", default="bicep")
cli = parser.parse_args().bicep
with tempfile.TemporaryDirectory() as tmp:
    work = Path(tmp)
    shutil.copy(Path(__file__).resolve().parents[1] / "main.bicep", work)
    params = work / "case.bicepparam"
    params.write_text("using './main.bicep'\nparam enableUtilityBlobLogs = true\nparam additionalProjectTags = { Portfolio: 'Migration', Environment: 'other' }\n", encoding="utf-8")
    subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "rg-migrate",
                    "--location", "eastus2", "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
    snapshot = json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))
    assert not snapshot["diagnostics"], snapshot["diagnostics"]
    resources = {r["type"].lower(): r for r in snapshot["predictedResources"]}
    project = resources["microsoft.migrate/migrateprojects"]
    assert project["properties"]["utilityStorageAccountId"] == resources["microsoft.storage/storageaccounts"]["id"]
    tags = resources["microsoft.resources/tags"]
    assert tags["id"].lower() == project["id"].lower() + "/providers/microsoft.resources/tags/default"
    assert tags["properties"]["tags"]["Portfolio"] == "Migration" and tags["properties"]["tags"]["Environment"] == "dev"
    diagnostic = resources["microsoft.insights/diagnosticsettings"]
    assert diagnostic["id"].startswith(resources["microsoft.storage/storageaccounts"]["id"] + "/blobServices/default/")
    assert {log["category"] for log in diagnostic["properties"]["logs"] if log["enabled"]} == {"StorageRead", "StorageWrite", "StorageDelete"}
    print("Verified utility storage, project-scoped tags and Blob service logs.")
