import os
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HELPERS = ROOT.parents[2] / "scripts/avm-bicep-batches"
sys.path.insert(0, str(HELPERS))
snapshot = runpy.run_path(str(HELPERS / "check.py"))["snapshot"]
cli = os.environ.get("BICEP_CLI", "bicep")
with tempfile.TemporaryDirectory() as folder:
    template = Path(folder, "inbox.json")
    subprocess.run([cli, "build", ROOT / "bicep/inbox.bicep", "--outfile", str(template)], check=True)
    plan = snapshot(cli, template, {"siteName": "mq-logic", "storageName": "mqinboxpilot", "vaultName": "mq-vault",
                                   "passwordSecretName": "queue-reader"}, "access")
    resources = plan["predictedResources"]
    container, = [r for r in resources if r["type"].endswith("/containers")]
    assert container["id"].endswith("/blobServices/default/containers/ibm-mq-receipts") and container["properties"]["publicAccess"] == "None"
    grants = [r for r in resources if r["type"].endswith("/roleAssignments")]
    assert len(grants) == 3
    ready, = [r for r in resources if r["type"].endswith("/queues")]
    assert ready["id"].endswith("/queueServices/default/queues/ibm-mq-ready")
    assert any(g["id"].startswith("[extensionResourceId('" + ready["id"] + "',") and
               g["properties"]["roleDefinitionId"].endswith("c6a89b2d-59bc-44d0-9896-0f6e12d7b80a") for g in grants)
    data_scope = "[extensionResourceId('" + container["id"] + "',"
    assert any(g["id"].startswith(data_scope) and g["properties"]["roleDefinitionId"].endswith("ba92f5b4-2d11-453d-a403-e96b0029c9fe") for g in grants)
    assert any("/secrets/queue-reader', 'Microsoft.Authorization/roleAssignments'" in g["id"] and
               g["properties"]["roleDefinitionId"].endswith("4633458b-17de-408a-b874-0445c86b69e6") for g in grants)
    print("Bicep receipt container and scoped workflow grants verified.")
