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
    baseline = {
        "publicNetworkAccess": "Enabled", "defaultAction": "Deny", "bypass": ["AzureServices", "Logging"],
        "ipRules": ["203.0.113.10"], "subnetIds": [f"{network}/virtualNetworks/client/subnets/allowed"],
        "resourceAccessRules": [{
            "resourceId": "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-file-sync/providers/Microsoft.StorageSync/storageSyncServices/storagesync-prod",
            "tenantId": "00000000-0000-0000-0000-000000000002",
        }],
        "incomingTrafficPolicy": "AllowAllTraffic",
    }
    routes = {"subnetId": subnet, "fileZoneId": file_zone, "syncZoneId": sync_zone}
    joined = {
        "domainName": "corp.example.org", "netBiosDomainName": "CORP", "forestName": "example.org",
        "domainGuid": "00000000-0000-0000-0000-000000000002", "domainSid": "S-1-5-21-111-222-333",
        "azureStorageSid": "S-1-5-21-111-222-333-1001", "samAccountName": "stfilesyncprod", "accountType": "Computer",
        "groups": {"readers": "00000000-0000-0000-0000-000000000010",
                   "contributors": "00000000-0000-0000-0000-000000000011",
                   "aclAdmins": "00000000-0000-0000-0000-000000000012"},
    }
    config_file = dest / "routes.json"
    for stage in ("default", "joined", "prepare", "restrict", "privateOnly", "public"):
        config = "using './main.bicep'\n"
        policy = baseline
        if stage == "privateOnly":
            policy = dict(baseline, publicNetworkAccess="Disabled", bypass=[], ipRules=[], subnetIds=[],
                          resourceAccessRules=[], incomingTrafficPolicy="AllowVirtualNetworksOnly")
        if stage == "public":
            policy = dict(baseline, defaultAction="Allow", ipRules=[], subnetIds=[], resourceAccessRules=[])
        if stage != "default":
            config_file.write_text(json.dumps(dict(routes, baseline=policy, restrictPublicAccess=stage == "restrict")))
            config += "param privateNetwork = loadJsonContent('./routes.json')\n"
        if stage == "joined":
            (dest / "joined.json").write_text(json.dumps(joined))
            config += "param adDs = loadJsonContent('./joined.json')\n"
        params.write_text(config, encoding="utf-8")
        subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite",
                        "--subscription-id", "00000000-0000-0000-0000-000000000001",
                        "--resource-group", "rg-file-sync"], check=True)
        plan = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        assert not plan["diagnostics"], plan["diagnostics"]
        resources = plan["predictedResources"]
        account, = [r for r in resources if r["type"] == "Microsoft.Storage/storageAccounts"]
        assignments = [r for r in resources if r["type"].lower() == "microsoft.authorization/roleassignments"]
        if stage == "joined":
            identity = account["properties"]["azureFilesIdentityBasedAuthentication"]
            assert identity == {"directoryServiceOptions": "AD", "defaultSharePermission": "None",
                                "activeDirectoryProperties": {k: v for k, v in joined.items() if k != "groups"}}
            roles = {"readers": "aba4ae5f-2193-4029-9191-0cb91df5e314",
                     "contributors": "0c867c2a-1d8c-454a-a3db-ab2ea1bdc8bb",
                     "aclAdmins": "bbf004e3-0e4b-4f86-ae4f-1f8fb47b357b"}
            assert len(assignments) == 3
            for key, role_id in roles.items():
                assignment, = [a for a in assignments if a["properties"]["principalId"] == joined["groups"][key]]
                assert assignment["properties"]["principalType"] == "Group"
                assert assignment["id"].rsplit("/providers/", 1)[0] == account["id"] + "/fileServices/default/shares/share-sync"
                assert assignment["properties"]["roleDefinitionId"].endswith("/" + role_id)
        else:
            assert not assignments and "azureFilesIdentityBasedAuthentication" not in account["properties"]
        sync, = [r for r in resources if r["type"] == "Microsoft.StorageSync/storageSyncServices"]
        restricted = stage == "restrict"
        assert sync["properties"]["incomingTrafficPolicy"] == ("AllowVirtualNetworksOnly" if restricted else policy["incomingTrafficPolicy"])
        if stage == "default":
            assert "networkAcls" not in account["properties"] and "publicNetworkAccess" not in account["properties"]
        else:
            assert account["properties"]["publicNetworkAccess"] == policy["publicNetworkAccess"]
            assert account["properties"]["networkAcls"] == {
                "defaultAction": "Deny" if restricted else policy["defaultAction"], "bypass": ",".join(policy["bypass"]) or "None",
                "ipRules": [] if restricted else [{"value": ip, "action": "Allow"} for ip in policy["ipRules"]],
                "virtualNetworkRules": [] if restricted else [{"id": sid, "action": "Allow"} for sid in policy["subnetIds"]],
                "resourceAccessRules": policy["resourceAccessRules"],
            }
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
    config_file.write_text(json.dumps(routes))
    missing = subprocess.run([cli, "build-params", str(params), "--outfile", str(dest / "missing.json")],
                             capture_output=True, text=True)
    assert missing.returncode != 0 and "baseline" in missing.stderr, missing.stderr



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
    print("Compiled template, deployment sample and six snapshots passed, including private AD DS share access. Missing access baseline rejected.")


if __name__ == "__main__":
    main()
