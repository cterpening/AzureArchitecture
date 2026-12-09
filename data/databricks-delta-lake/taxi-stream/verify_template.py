"""Inspect the compiled main entry point and evaluate the shared ARM module."""
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

SOURCE = Path(__file__).resolve().parent
IDENTITY = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.ManagedIdentity/userAssignedIdentities/register"
PRINCIPAL = "00000000-0000-0000-0000-000000000002"


def verify(bicep, root):
    compiled = json.loads(subprocess.check_output([bicep, "build", str(root / "main.bicep"), "--stdout"]))
    resources = compiled["resources"]
    if isinstance(resources, dict):
        resources = resources.values()
    registration, = [r for r in resources if r["name"] == "register-taxi-stream"]
    assert "taxiJob" in registration["condition"] and compiled["parameters"]["taxiJob"].get("defaultValue") is None
    params = registration["properties"]["parameters"]
    assert "workspaceUrl" in params["workspaceHost"]["value"]
    assert "/api/2.2/jobs/create" in params["publisher"]["value"] or "loadTextContent" in params["publisher"]["value"] or "variables(" in params["publisher"]["value"]
    with tempfile.TemporaryDirectory() as temp:
        target = Path(temp)
        shutil.copy(SOURCE / "registration.json", target)
        for brokers in (False, True):
            job = {"name": "taxi-check", "identityId": IDENTITY, "cliVersion": "2.77.0",
                   "clusterId": "existing", "runAsApplicationId": PRINCIPAL,
                   "configuration": {"mode": "autoloader"}}
            if brokers:
                job["brokerReceiverObjectId"] = PRINCIPAL
                job["configuration"] = {"mode": "eventhubs", "namespace": "taxi-example",
                                        "rides_hub": "rides", "fares_hub": "fares"}
            (target / "settings.json").write_text(json.dumps(job))
            param = target / "check.bicepparam"
            param.write_text("using 'registration.json'\nparam location = 'eastus2'\n"
                "param workspaceHost = 'adb-demo.azuredatabricks.net'\nparam publisher = 'print(1)'\n"
                "param notebook = 'print(2)'\nparam settings = loadJsonContent('settings.json')\n")
            subprocess.run([bicep, "snapshot", str(param), "--mode", "overwrite", "--resource-group", "rg-test",
                "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
            snap = json.loads(param.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snap["diagnostics"], snap["diagnostics"]
            rows = snap["predictedResources"]
            publisher, = [r for r in rows if r["type"] == "Microsoft.Resources/deploymentScripts"]
            assert IDENTITY in publisher["identity"]["userAssignedIdentities"]
            assert publisher["properties"]["environmentVariables"][0]["value"] == "adb-demo.azuredatabricks.net"
            hubs = [r for r in rows if r["type"].endswith("/eventhubs")]
            grants = [r for r in rows if r["type"].endswith("/roleAssignments")]
            assert len(hubs) == len(grants) == (2 if brokers else 0)
            for hub in hubs:
                grant, = [r for r in grants if r["id"].startswith(hub["id"] + "/providers/")]
                assert grant["properties"]["principalId"] == PRINCIPAL
                assert grant["properties"]["roleDefinitionId"].endswith("/a638d3c7-ab3a-418d-83e6-5f17a39d4fde")
    print("Registration gate and both source snapshots passed.")
