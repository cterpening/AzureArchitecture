"""Check the compiled cloud endpoint, staged authentication and storage grants."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]

def verify(template, sample):
    params = template["parameters"]
    assert params["cloudEndpointMode"]["defaultValue"] == "disabled"
    assert set(params["cloudEndpointMode"]["allowedValues"]) == {"disabled", "prepareIdentity", "enabled"}
    assert sample["cloudEndpointMode"]["value"] == "enabled"
    resources = template["resources"]
    endpoint, = [r for r in resources.values() if r["type"].endswith("/cloudEndpoints")]
    assert endpoint["condition"] == "[equals(parameters('cloudEndpointMode'), 'enabled')]"
    assert "parameters('cloudEndpointName')" in endpoint["name"] and "sync-group-main" in endpoint["name"]
    assert sample["cloudEndpointName"]["value"] == params["cloudEndpointName"]["defaultValue"]
    props = endpoint["properties"]
    assert props["azureFileShareName"] == "share-sync" and "share-sync" in resources["fileShare"]["name"]
    assert "'Microsoft.Storage/storageAccounts'" in props["storageAccountResourceId"]
    assert props["storageAccountTenantId"] == "[tenant().tenantId]"
    assert {"syncGroup", "fileShare", "endpointAccess"} <= set(endpoint["dependsOn"])
    service = resources["storageSync"]
    assert "'SystemAssigned'" in service["identity"] and "'disabled'" in service["identity"]
    assert "equals(parameters('cloudEndpointMode'), 'enabled')" in service["properties"]
    assert "createObject('useIdentity', true())" in service["properties"]
    access = resources["endpointAccess"]
    assert access["condition"] == "[not(equals(parameters('cloudEndpointMode'), 'disabled'))]"
    assert "storageSync" in access["dependsOn"] and "fileShare" in access["dependsOn"]
    assert ".identity.principalId" in access["properties"]["parameters"]["syncPrincipalId"]["value"]
    nested = access["properties"]["template"]
    roles = [a for a in nested["resources"] if a["type"] == "Microsoft.Authorization/roleAssignments"]
    assert len(roles) == 2
    for scope, variable, role_id in [
        ("Microsoft.Storage/storageAccounts", "accountContributor", "17d1049b-9a84-46fb-8f53-869881c3d3ab"),
        ("Microsoft.Storage/storageAccounts/fileServices/shares", "fileContributor", "69566ab7-960f-475b-8e7c-b3118f30c6bd"),
    ]:
        role, = [a for a in roles if f"'{scope}'" in a["scope"]]
        assert role["properties"]["roleDefinitionId"] == f"[variables('{variable}')]"
        assert role_id in nested["variables"][variable]
        assert role["properties"]["principalId"] == "[parameters('syncPrincipalId')]"
        assert "parameters('syncPrincipalId')" in role["name"]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as temporary:
        dest = Path(temporary)
        for command, source, output in [("build", "main.bicep", "main.json"),
                                        ("build-params", "main.bicepparam", "params.json")]:
            subprocess.run([cli, command, str(ROOT / source), "--no-restore", "--outfile", str(dest / output)], check=True)
        template = json.loads((dest / "main.json").read_text(encoding="utf-8-sig"))
        sample = json.loads((dest / "params.json").read_text(encoding="utf-8-sig"))["parameters"]
        verify(template, sample)
    print("Compiled template and deployment sample passed.")


if __name__ == "__main__":
    main()
