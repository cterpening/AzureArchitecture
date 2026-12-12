"""Check regional placement and fully evaluated broker, SMB, DNS and access resources."""
import argparse
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT.parents[2] / "scripts" / "avm-bicep-batches"
sys.path.insert(0, str(TOOLS))
snapshot = runpy.run_path(str(TOOLS / "check.py"))["snapshot"]
SUB = "/subscriptions/00000000-0000-0000-0000-000000000001"


def main(cli):
    config = {"desktopGroupId": "00000000-0000-0000-0000-000000000010", "domainName": "corp.example.test",
              "domainGuid": "00000000-0000-0000-0000-000000000011", "storageDnsSuffix": "core.windows.net",
              "privateFileZoneId": SUB + "/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.file.core.windows.net",
              "logAnalyticsWorkspaceId": SUB + "/resourceGroups/ops/providers/Microsoft.OperationalInsights/workspaces/log-dr",
              "regions": {}}
    for slot, location in [("primary", "eastus2"), ("secondary", "centralus")]:
        rg = "rg-" + slot
        config["regions"][slot] = {"location": location, "resourceGroup": rg, "storageAccount": "stprofile" + slot,
                                  "subnetId": f"{SUB}/resourceGroups/{rg}/providers/Microsoft.Network/virtualNetworks/avd/subnets/pe"}
    with tempfile.TemporaryDirectory() as folder:
        template = Path(folder) / "main.json"
        subprocess.run([cli, "build", str(ROOT / "main.bicep"), "--outfile", str(template)], check=True)
        result = snapshot(cli, template, config, "paired")
        resources = {r["id"].lower(): r for r in result["predictedResources"]}
        assert isinstance(result["outputs"]["drill"], dict)
        for slot, settings in config["regions"].items():
            site = result["outputs"]["drill"][slot]
            pool, app, work = [resources[site[k].lower()] for k in ["pool","app","workspace"]]
            assert pool["properties"]["hostPoolType"] == "Pooled" and pool["location"] == settings["location"]
            assert resources[pool["id"].lower() + "/providers/microsoft.insights/diagnosticsettings/broker-health"]["properties"]["workspaceId"] == config["logAnalyticsWorkspaceId"]
            assert pool["tags"]["DataClassification"] == "Confidential"
            assert app["properties"]["hostPoolArmPath"] == pool["id"] and work["properties"]["applicationGroupReferences"] == [app["id"]]
            account, = [r for r in resources.values() if r["type"] == "Microsoft.Storage/storageAccounts" and r["location"] == settings["location"]]
            assert account["properties"]["azureFilesIdentityBasedAuthentication"]["directoryServiceOptions"] == "AADKERB"
            assert account["properties"]["publicNetworkAccess"] == "Disabled"
            assert site["share"] == chr(92)*2 + settings["storageAccount"] + ".file.core.windows.net" + chr(92) + "profiles"
            share = resources[account["id"].lower() + "/fileservices/default/shares/profiles"]
            assert share["properties"]["enabledProtocols"] == "SMB"
            endpoint, = [r for r in resources.values() if r["type"] == "Microsoft.Network/privateEndpoints" and r["location"] == settings["location"]]
            assert endpoint["properties"]["privateLinkServiceConnections"][0]["properties"]["privateLinkServiceId"] == account["id"]
            assert endpoint["properties"]["subnet"]["id"] == settings["subnetId"]
            assert resources[endpoint["id"].lower() + "/privatednszonegroups/default"]["properties"]["privateDnsZoneConfigs"][0]["properties"]["privateDnsZoneId"] == config["privateFileZoneId"]
            assert any(r["id"].lower().startswith(share["id"].lower() + "/providers/microsoft.authorization/roleassignments/") for r in resources.values())
        print("Both regional host pools, app groups/workspaces, profile shares, identity and private DNS bindings verified.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
