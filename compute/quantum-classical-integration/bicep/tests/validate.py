"""Evaluate Quantum workspace, scoped permissions and storage settings in offline Bicep snapshots."""

import argparse
from copy import deepcopy
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


BICEP = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"
GROUP = "00000000-0000-0000-0000-000000000022"
STORAGE_ROLES = {"17d1049b-9a84-46fb-8f53-869881c3d3ab", "ba92f5b4-2d11-453d-a403-e96b0029c9fe"}


def check(resources, group, monitoring):
    def selected(kind):
        return [r for r in resources if r["type"] == kind]

    storage, = selected("Microsoft.Storage/storageAccounts")
    workspace, = selected("Microsoft.Quantum/workspaces")
    assert workspace["identity"]["type"] == "SystemAssigned"
    assert workspace["properties"] == {
        "workspaceKind": "V1", "apiKeyEnabled": False, "storageAccount": storage["id"],
        "providers": [{"providerId": "ionq", "providerSku": "pay-as-you-go-cred"}],
    }
    assert storage["sku"]["name"] == "Standard_LRS"
    assert storage["properties"]["publicNetworkAccess"] == "Enabled"
    assert storage["properties"]["supportsHttpsTrafficOnly"] and storage["properties"]["minimumTlsVersion"] == "TLS1_2"
    assert not storage["properties"]["allowSharedKeyAccess"] and not storage["properties"]["allowBlobPublicAccess"]
    grants = selected("Microsoft.Authorization/roleAssignments")
    for grant in grants:
        scope = grant["id"].split("/providers/Microsoft.Authorization/")[0]
        props = grant["properties"]
        if props["principalType"] == "Group":
            assert group and scope == workspace["id"] and props["principalId"] == GROUP
            assert props["roleDefinitionId"].endswith("/c1410b24-3e69-4857-8f86-4d0a2e603250")
        else:
            assert scope == storage["id"] and props["principalType"] == "ServicePrincipal"
            assert workspace["id"] in props["principalId"] and props["principalId"].endswith(".identity.principalId]")
    assert {g["properties"]["roleDefinitionId"].split("/")[-1] for g in grants
            if g["properties"]["principalType"] == "ServicePrincipal"} == STORAGE_ROLES
    assert len(grants) == 2 + int(group)
    logs = selected("Microsoft.OperationalInsights/workspaces")
    settings = selected("Microsoft.Insights/diagnosticSettings")
    assert len(settings) == len(logs) == int(monitoring)
    if monitoring:
        assert settings[0]["id"].startswith(storage["id"] + "/blobServices/default/providers/")
        props = settings[0]["properties"]
        assert props["workspaceId"] == logs[0]["id"] and props["logAnalyticsDestinationType"] == "Dedicated"
        assert {log["category"] for log in props["logs"] if log["enabled"]} == {"StorageRead", "StorageWrite", "StorageDelete"}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    example = (BICEP / "example.bicepparam").read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        shutil.copyfile(BICEP / "main.bicep", root / "main.bicep")
        subprocess.run([cli, "build", str(root / "main.bicep")], check=True)
        for name, group, monitoring in [("example", True, True), ("minimal", False, False)]:
            path = root / f"{name}.bicepparam"
            params = example if group else ("\n".join(line for line in example.splitlines()
                                                       if not line.startswith("param submitterGroupId"))
                                            + "\nparam enableMonitoring = false\n")
            path.write_text(params, encoding="utf-8")
            subprocess.run([cli, "build-params", str(path)], check=True)
            subprocess.run([cli, "snapshot", str(path), "--mode", "overwrite", "--location", "eastus",
                            "--resource-group", "rg-test", "--subscription-id", SUB], check=True)
            snap = json.loads(path.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snap["diagnostics"], snap["diagnostics"]
            check(snap["predictedResources"], group, monitoring)
            if group:
                tampered = deepcopy(snap["predictedResources"])
                storage = next(r for r in tampered if r["type"] == "Microsoft.Storage/storageAccounts")
                storage["properties"]["allowSharedKeyAccess"] = True
                try:
                    check(tampered, group, monitoring)
                except AssertionError:
                    pass
                else:
                    raise AssertionError("Shared-key storage access passed the Quantum contract.")
    print("Two Bicep snapshots, sample parameters and the negative storage access control passed.")


if __name__ == "__main__":
    main()
