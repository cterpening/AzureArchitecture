"""Inspect the compiled main entry point and evaluate the shared ARM module."""
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

SOURCE = Path(__file__).resolve().parent
IDENTITY = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.ManagedIdentity/userAssignedIdentities/register"
PRINCIPAL = "00000000-0000-0000-0000-000000000002"


def check_registration(compiled, resource, setting, notebook):
    assert setting in resource["condition"] and compiled["parameters"][setting].get("defaultValue") is None
    params = resource["properties"]["parameters"]
    assert params["settings"]["value"] == f"[parameters('{setting}')]"
    assert "workspaceUrl" in params["workspaceHost"]["value"]
    for name, source in (("publisher", SOURCE / "register.py"), ("notebook", notebook)):
        content = params[name]["value"]
        variable = re.fullmatch(r"\[variables\('([^']+)'\)\]", content)
        if variable:
            content = compiled["variables"][variable.group(1)]
        assert content.splitlines() == source.read_text(encoding="utf-8").splitlines(), source


def verify(bicep, root, *, shipment_mlops):
    compiled = json.loads(subprocess.check_output([bicep, "build", str(root / "main.bicep"), "--stdout"]))
    resources = compiled["resources"]
    if isinstance(resources, dict):
        resources = resources.values()
    registration, = [r for r in resources if r["name"] == "register-taxi-stream"]
    check_registration(compiled, registration, "taxiJob", SOURCE / "pipeline.py")
    scenarios = [("taxi-stream", False), ("taxi-stream", True)]
    if shipment_mlops:
        mlops, = [r for r in resources if r["name"] == "register-shipment-mlops"]
        check_registration(compiled, mlops, "mlopsJob", SOURCE.parent / "mlops" / "model_workflow.py")
        assert mlops["properties"]["parameters"]["profile"]["value"] == "shipment-mlops"
        scenarios.append(("shipment-mlops", False))
    with tempfile.TemporaryDirectory() as temp:
        target = Path(temp)
        shutil.copy(SOURCE / "registration.json", target)
        for profile, brokers in scenarios:
            job = {"name": "taxi-check", "identityId": IDENTITY, "cliVersion": "2.77.0",
                   "clusterId": "existing", "runAsApplicationId": PRINCIPAL,
                   "configuration": {"mode": "autoloader"}}
            if brokers:
                job["brokerReceiverObjectId"] = PRINCIPAL
                job["configuration"] = {"mode": "eventhubs", "namespace": "taxi-example",
                                        "rides_hub": "rides", "fares_hub": "fares"}
            if profile == "shipment-mlops":
                job = json.loads((SOURCE.parent / "mlops" / "job.example.json").read_text())
            (target / "settings.json").write_text(json.dumps(job))
            param = target / "check.bicepparam"
            param.write_text("using 'registration.json'\nparam location = 'eastus2'\n"
                "param workspaceHost = 'adb-demo.azuredatabricks.net'\nparam publisher = 'print(1)'\n"
                f"param notebook = 'print(2)'\nparam settings = loadJsonContent('settings.json')\nparam profile = '{profile}'\n")
            subprocess.run([bicep, "snapshot", str(param), "--mode", "overwrite", "--resource-group", "rg-test",
                "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
            snap = json.loads(param.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snap["diagnostics"], snap["diagnostics"]
            rows = snap["predictedResources"]
            publisher, = [r for r in rows if r["type"] == "Microsoft.Resources/deploymentScripts"]
            assert job["identityId"] in publisher["identity"]["userAssignedIdentities"]
            env = {item["name"]: item["value"] for item in publisher["properties"]["environmentVariables"]}
            assert env["WORKSPACE_HOST"] == "adb-demo.azuredatabricks.net" and env["JOB_PROFILE"] == profile
            assert publisher["name"] == profile + "-registration" and json.loads(env["JOB_SETTINGS"]) == job
            hubs = [r for r in rows if r["type"].endswith("/eventhubs")]
            grants = [r for r in rows if r["type"].endswith("/roleAssignments")]
            assert len(hubs) == len(grants) == (2 if brokers else 0)
            for hub in hubs:
                grant, = [r for r in grants if r["id"].startswith(hub["id"] + "/providers/")]
                assert grant["properties"]["principalId"] == PRINCIPAL
                assert grant["properties"]["roleDefinitionId"].endswith("/a638d3c7-ab3a-418d-83e6-5f17a39d4fde")
    print(f"{root.parent.name} registration gates and {len(scenarios)} snapshots passed.")
