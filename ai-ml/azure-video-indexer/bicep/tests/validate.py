"""Check media storage creation/reuse and scoped authorization in the compiled template."""

import argparse
import json
from pathlib import Path
import subprocess


def verify(template):
    resources = {resource["type"]: resource for resource in template["resources"]}
    storage = resources["Microsoft.Storage/storageAccounts"]
    indexer = resources["Microsoft.VideoIndexer/accounts"]
    grant = resources["Microsoft.Resources/deployments"]
    assert template["parameters"]["existingStorageAccountId"]["defaultValue"] == ""
    assert template["variables"]["createStorage"] == "[empty(parameters('existingStorageAccountId'))]"
    assert storage["condition"] == "[variables('createStorage')]"
    assert storage["kind"] == "StorageV2" and storage["sku"]["name"] == "Standard_LRS"
    storage_id = "resourceId('Microsoft.Storage/storageAccounts', variables('storageAccountName'))"
    indexer_id = "resourceId('Microsoft.VideoIndexer/accounts', " + indexer["name"][1:-1] + ")"
    assert indexer["properties"]["storageServices"]["resourceId"] == (
        f"[if(variables('createStorage'), {storage_id}, parameters('existingStorageAccountId'))]"
    )
    assert f"[{storage_id}]" in indexer["dependsOn"] and indexer["identity"]["type"] == "SystemAssigned"
    assert template["parameters"]["assignStorageRole"]["defaultValue"] is True
    assert grant["condition"] == "[parameters('assignStorageRole')]" and f"[{indexer_id}]" in grant["dependsOn"]
    assert grant["subscriptionId"] == "[if(variables('createStorage'), subscription().subscriptionId, variables('storageIdParts')[2])]"
    assert grant["resourceGroup"] == "[if(variables('createStorage'), resourceGroup().name, variables('storageIdParts')[4])]"
    params = grant["properties"]["parameters"]
    assert params["storageAccountName"]["value"] == storage["name"]
    assert params["principalId"]["value"] == f"[reference({indexer_id}, '{indexer['apiVersion']}', 'full').identity.principalId]"
    module = grant["properties"]["template"]
    role, = module["resources"]
    assert module["variables"]["blobContributor"] == "ba92f5b4-2d11-453d-a403-e96b0029c9fe"
    assert role["type"] == "Microsoft.Authorization/roleAssignments"
    assert role["scope"] == "[resourceId('Microsoft.Storage/storageAccounts', parameters('storageAccountName'))]"
    assert "parameters('principalId')" in role["name"]
    assert role["properties"] == {
        "roleDefinitionId": "[subscriptionResourceId('Microsoft.Authorization/roleDefinitions', variables('blobContributor'))]",
        "principalId": "[parameters('principalId')]",
        "principalType": "ServicePrincipal",
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    source = Path(__file__).resolve().parents[1] / "main.bicep"
    result = subprocess.run([parser.parse_args().bicep, "build", str(source), "--no-restore", "--stdout"],
                            check=True, stdout=subprocess.PIPE, encoding="utf-8")
    verify(json.loads(result.stdout))
