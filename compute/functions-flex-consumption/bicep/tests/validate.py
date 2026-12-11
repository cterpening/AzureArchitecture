"""Verify the compiled Flex app's runtime, identity, deployment storage and monitoring."""
import argparse
import json
from pathlib import Path
import subprocess


def check(template):
    resources = {resource["type"]: resource for resource in template["resources"]}
    site = resources["Microsoft.Web/sites"]
    plan = resources["Microsoft.Web/serverfarms"]
    assert plan["sku"] == {"name": "FC1", "tier": "FlexConsumption"}
    assert plan["properties"]["reserved"] and site["identity"]["type"] == "SystemAssigned"
    assert template["parameters"]["dotnetVersion"]["defaultValue"] == "11.0"
    config = site["properties"]["functionAppConfig"]
    assert config["runtime"] == {
        "name": "[if(empty(parameters('contentFoundryAccount')), 'dotnet-isolated', 'python')]",
        "version": "[if(empty(parameters('contentFoundryAccount')), parameters('dotnetVersion'), '3.12')]",
    }
    assert config["scaleAndConcurrency"] == {"maximumInstanceCount": 100, "instanceMemoryMB": 2048}
    storage = config["deployment"]["storage"]
    assert storage["type"] == "blobContainer" and storage["authentication"] == {"type": "SystemAssignedIdentity"}
    assert "primaryEndpoints.blob" in storage["value"] and "function-releases" in storage["value"]
    container = resources["Microsoft.Storage/storageAccounts/blobServices/containers"]
    assert container["properties"]["publicAccess"] == "None"
    assert any(container["type"] in entry for entry in site["dependsOn"])
    role = resources["Microsoft.Authorization/roleAssignments"]
    assert ".identity.principalId" in role["properties"]["principalId"] and role["scope"].startswith("[resourceId('Microsoft.Storage/storageAccounts'")
    assert "b7e6dc6d-f1e8-4753-8033-0f276bb0955b" in template["variables"]["blobOwnerRole"]
    settings = str(site["properties"]["siteConfig"]["appSettings"])
    assert "AzureWebJobsStorage__accountName" in settings and "listKeys" not in settings
    assert not any(name in settings for name in ("FUNCTIONS_WORKER_RUNTIME", "FUNCTIONS_EXTENSION_VERSION", "WEBSITE_RUN_FROM_PACKAGE"))
    for resource_type in ("Microsoft.OperationalInsights/workspaces", "Microsoft.Insights/components", "Microsoft.Insights/diagnosticSettings"):
        assert resources[resource_type]["condition"] == "[parameters('enableMonitoring')]"
    assert "parameters('enableMonitoring')" in settings
    assert template["parameters"]["sciStorageAccountName"]["defaultValue"] == ""
    assert "SCI_STORAGE_BLOB_ENDPOINT" in settings and "sciStorageAccountName" in settings
    nested = next(r for r in template["resources"] if r["name"] == "sci-storage")
    assert "not(empty(parameters('sciStorageAccountName')))" in nested["condition"]
    lake_template = nested["properties"]["template"]
    storage = next(r for r in lake_template["resources"] if r["type"] == "Microsoft.Storage/storageAccounts")
    assert storage["properties"]["isHnsEnabled"] and not storage["properties"]["allowSharedKeyAccess"]
    assert lake_template["variables"]["names"] == ["measurements", "scores"]
    grant = next(r for r in lake_template["resources"] if r["type"] == "Microsoft.Authorization/roleAssignments")
    assert "blobServices/containers" in grant["scope"]
    assert grant["properties"]["principalId"] == "[parameters('principalId')]"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    path = Path(__file__).resolve().parents[1] / "main.bicep"
    compiled = subprocess.check_output([args.bicep, "build", str(path), "--no-restore", "--stdout"], encoding="utf-8")
    check(json.loads(compiled))
    print("Flex runtime, storage identity and conditional monitoring passed.")
