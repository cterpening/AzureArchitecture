"""Compile the entry point and evaluate extractor and publisher access snapshots."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRINCIPAL = "00000000-0000-4000-8000-000000000009"


def main(bicep):
    root = json.loads(subprocess.check_output([bicep, "build", str(ROOT / "main.bicep"), "--stdout"]))
    # ARM can evaluate runtime references on conditional resources before the resource PUT.
    compiled = root["resources"]
    secret = compiled["appInsightsKeySecret"]
    slot_grant = compiled["slotKvSecretsUser"]
    assert secret["properties"]["value"] == "[if(parameters('enableMonitoring'), reference('appInsights').InstrumentationKey, '')]"
    assert slot_grant["properties"]["principalId"] == (
        "[if(parameters('enableDeploymentSlots'), reference('deploymentSlot', '2023-01-01', 'full').identity.principalId, '')]")
    assert "resourceId('Microsoft.KeyVault/vaults'" in slot_grant["scope"]
    resources = root["resources"]
    if isinstance(resources, dict):
        resources = resources.values()
    grant, = [r for r in resources if r["name"] == "apiops-service-access"]
    assert root["parameters"]["apiopsAccess"].get("defaultValue") is None
    assert "apiopsAccess" in grant["condition"]
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        shutil.copy(ROOT / "apiops-access.bicep", directory)
        for mode in ("extract", "publish"):
            param = directory / f"{mode}.bicepparam"
            param.write_text("using './apiops-access.bicep'\nparam serviceName = 'release-apim'\n"
                             f"param principalId = '{PRINCIPAL}'\nparam mode = '{mode}'\n")
            subprocess.run([bicep, "snapshot", str(param), "--mode", "overwrite", "--subscription-id",
                            "00000000-0000-4000-8000-000000000001", "--resource-group", "rg-test"], check=True)
            plan = json.loads(param.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not plan["diagnostics"], plan["diagnostics"]
            resources = plan["predictedResources"]
            assignments = [r for r in resources if r["type"].endswith("/roleAssignments")]
            assert len(assignments) == (3 if mode == "publish" else 1)
            assert all(r["properties"]["principalId"] == PRINCIPAL for r in assignments)
            scoped = [r for r in assignments if "/service/release-apim/providers/Microsoft.Authorization/roleAssignments/" in r["id"]]
            assert len(scoped) == (2 if mode == "publish" else 1)
            assert any(r["properties"]["roleDefinitionId"].endswith("acdd72a7-3385-48ef-bd42-f606fba81ae7") for r in assignments)
            roles = [r for r in resources if r["type"].endswith("/roleDefinitions")]
            if mode == "publish":
                role, = [r for r in roles if "publisher" in r["properties"]["roleName"]]
                lookup, = [r for r in roles if "lookup" in r["properties"]["roleName"]]
                assert lookup["properties"]["permissions"][0]["actions"] == ["Microsoft.Resources/subscriptions/resourceGroups/read"]
                assert any(r["properties"]["roleDefinitionId"] == lookup["id"] for r in assignments if r not in scoped)
                assert set(role["properties"]["permissions"][0]["actions"]) == {
                    "Microsoft.ApiManagement/service/apis/write", "Microsoft.ApiManagement/service/apis/operations/write",
                    "Microsoft.ApiManagement/service/apis/policies/write"}
                assert any(r["properties"]["roleDefinitionId"] == role["id"] for r in scoped)
            else:
                assert not roles
    print("Default gate, extractor and per-service publisher passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
