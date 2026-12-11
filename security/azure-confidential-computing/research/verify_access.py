"""Check private endpoints, DNS, audit and every scoped data-plane grant in the Bicep graph."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"
RG = f"/subscriptions/{SUB}/resourceGroups/rg-research"
ROLES = {"read":"2a2b9908-6ea1-4ae2-8e65-a410df84e7d1","write":"ba92f5b4-2d11-453d-a403-e96b0029c9fe"}
PRINCIPALS = {name:f"10000000-0000-0000-0000-{i:012d}" for i,name in enumerate(("owner","researcher","reviewer","publisher","consumer"),1)}
PROFILE = dict(principals=PRINCIPALS,releaseSubnetId=RG+"/providers/Microsoft.Network/virtualNetworks/approved/subnets/release",
               blobDnsZoneId=RG+"/providers/Microsoft.Network/privateDnsZones/privatelink.blob.core.windows.net",
               auditWorkspaceId=RG+"/providers/Microsoft.OperationalInsights/workspaces/audit")


def fixtures(binary,variant):
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        subprocess.run([binary,"build",str(ROOT/variant/"main.bicep"),"--outfile",str(root/"entry.json")],check=True)
        for label,settings in (("baseline",None),("enabled",PROFILE),
                               ("same-role",dict(PROFILE,principals=dict(PRINCIPALS,publisher=PRINCIPALS["researcher"])))):
            params = root/"test.bicepparam"
            params.write_text("using './entry.json'\nparam adminPassword = 'Synthetic-Only-Validation-123!'\n" +
                              (f"param researchExport = json('{json.dumps(settings)}')\n" if settings else ""),encoding="utf-8")
            proc = subprocess.run([binary,"snapshot",str(params),"--mode","overwrite","--subscription-id",SUB,
                                   "--resource-group","rg-research","--location","eastus2"],capture_output=True,text=True)
            if label == "same-role":
                evidence = proc.stdout+proc.stderr if proc.returncode else params.with_suffix(".snapshot.json").read_text()
                assert "Use five different identities" in evidence, evidence[:700]
                continue
            assert proc.returncode == 0, proc.stderr
            snap = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snap["diagnostics"],snap["diagnostics"]
            resources = snap["predictedResources"]
            stores = [r for r in resources if r["type"].lower()=="microsoft.storage/storageaccounts" and r["name"].startswith(("strlab","strpub"))]
            assert len(stores) == (2 if settings else 0),stores
            if not settings:
                continue
            for account in stores:
                assert account["properties"]["publicNetworkAccess"]=="Disabled" and not account["properties"]["allowSharedKeyAccess"]
            expected = {("owner","source","write"),("researcher","source","read"),("researcher","candidates","write"),
                        ("reviewer","candidates","read"),("reviewer","reviews","write"),("publisher","candidates","read"),
                        ("publisher","reviews","read"),("publisher","released","write"),("consumer","released","read")}
            actors = {v:k for k,v in PRINCIPALS.items()}
            grants = set()
            for r in resources:
                if r["type"].lower().endswith("/roleassignments") and r["properties"]["principalId"] in actors:
                    logical = r["id"].lower().split("/containers/")[1].split("/")[0]
                    role = r["properties"]["roleDefinitionId"].split("/")[-1]
                    grants.add((actors[r["properties"]["principalId"]],logical,next(k for k,v in ROLES.items() if v == role)))
            assert grants == expected,grants^expected
            endpoints = [r for r in resources if r["type"].lower()=="microsoft.network/privateendpoints"]
            links = {r["properties"]["privateLinkServiceConnections"][0]["properties"]["privateLinkServiceId"].split("/")[-1]:r for r in endpoints}
            assert set(links)=={r["name"] for r in stores}
            for account,endpoint in links.items():
                subnet = endpoint["properties"]["subnet"]["id"]
                assert (subnet==PROFILE["releaseSubnetId"] if account.startswith("strpub") else subnet.endswith("/subnets/snet-confidential"))
            zones = [r for r in resources if r["type"].lower().endswith("/privatednszonegroups")]
            assert len(zones)==2 and all(r["properties"]["privateDnsZoneConfigs"][0]["properties"]["privateDnsZoneId"]==PROFILE["blobDnsZoneId"] for r in zones)
            logs = [r for r in resources if r["type"].lower().endswith("diagnosticsettings") and r["name"].endswith("research-access")]
            assert len(logs)==2 and all(r["properties"]["workspaceId"]==PROFILE["auditWorkspaceId"] for r in logs)
        print(variant,"passed disabled, enabled and conflicting-identity settings.")


if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--bicep",default="bicep")
    binary=parser.parse_args().bicep
    for entry in ("bicep","AVM_Bicep"):
        fixtures(binary,entry)
