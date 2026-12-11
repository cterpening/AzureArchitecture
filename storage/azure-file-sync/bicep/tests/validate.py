"""Check the compiled cloud endpoint, staged authentication and storage grants."""
import argparse
import json
from pathlib import Path
import shutil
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


def verify_private_routes(cli, dest):
    for source in ROOT.glob("*.bicep"):
        shutil.copy(source, dest)
    network = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network"
    subnet = f"{network}/virtualNetworks/hub/subnets/endpoints"
    file_zone = f"{network}/privateDnsZones/privatelink.file.core.windows.net"
    sync_zone = f"{network}/privateDnsZones/privatelink.afs.azure.net"
    params = dest / "routes.bicepparam"
    for stage in ("default", "prepare", "restrict"):
        config = "using './main.bicep'\n"
        if stage != "default":
            config += (f"param privateNetwork = {{\n  subnetId: '{subnet}'\n"
                       f"  fileZoneId: '{file_zone}'\n  syncZoneId: '{sync_zone}'\n")
            if stage == "restrict":
                config += "  restrictPublicAccess: true\n"
            config += "}\n"
        params.write_text(config, encoding="utf-8")
        subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite",
                        "--subscription-id", "00000000-0000-0000-0000-000000000001",
                        "--resource-group", "rg-file-sync"], check=True)
        plan = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        assert not plan["diagnostics"], plan["diagnostics"]
        resources = plan["predictedResources"]
        account, = [r for r in resources if r["type"] == "Microsoft.Storage/storageAccounts"]
        sync, = [r for r in resources if r["type"] == "Microsoft.StorageSync/storageSyncServices"]
        restricted = stage == "restrict"
        assert sync["properties"]["incomingTrafficPolicy"] == ("AllowVirtualNetworksOnly" if restricted else "AllowAllTraffic")
        acl = None if stage == "default" else {"defaultAction": "Deny" if restricted else "Allow", "bypass": "AzureServices"}
        assert account["properties"].get("networkAcls") == acl
        endpoints = {r["id"]: r for r in resources if r["type"] == "Microsoft.Network/privateEndpoints"}
        groups = {r["id"].rsplit("/privateDnsZoneGroups/", 1)[0]: r for r in resources if r["type"].endswith("/privateDnsZoneGroups")}
        assert endpoints.keys() == groups.keys()
        if stage == "default":
            assert not endpoints
            continue
        expected = {"file": (account["id"], file_zone), "Afs": (sync["id"], sync_zone)}
        assert len(endpoints) == 2
        for endpoint_id, endpoint in endpoints.items():
            assert endpoint["properties"]["subnet"]["id"] == subnet
            connection, = endpoint["properties"]["privateLinkServiceConnections"]
            group, = connection["properties"]["groupIds"]
            dns, = groups[endpoint_id]["properties"]["privateDnsZoneConfigs"]
            assert (connection["properties"]["privateLinkServiceId"], dns["properties"]["privateDnsZoneId"]) == expected.pop(group)
        assert not expected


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
        verify_private_routes(cli, dest)
    print("Compiled template, deployment sample and three private networking snapshots passed.")


if __name__ == "__main__":
    main()
