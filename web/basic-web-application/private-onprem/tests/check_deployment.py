"""Evaluate the private App Service deployment in a fresh hub and an existing DNS hub."""
import argparse
import base64
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-4000-8000-000000000001"
GROUP = "apps"
HUB = dict(resourceGroup="hub", vnetName="hybrid-hub", firewallIp="10.1.0.4", resolverIp="10.1.1.4",
           firewallPolicyId=f"/subscriptions/{SUB}/resourceGroups/hub/providers/Microsoft.Network/firewallPolicies/firewall", ruleGroupPriority=450)
BASE = dict(name="onpremtest", location="eastus2", hub=HUB, onpremCidr="192.168.10.0/24",
            sqlAdmin=dict(login="Private SQL Administrators",objectId="00000000-0000-4000-8000-000000000002"))


def snapshot(cli, work, values, rejected=False):
    params = work / "case.bicepparam"
    params.write_text("using './main.json'\n" + "".join(f"param {k} = json('{json.dumps(v)}')\n" for k,v in values.items()))
    run = subprocess.run([cli,"snapshot",str(params),"--mode","overwrite","--subscription-id",SUB,"--resource-group",GROUP,"--location","eastus2",
                          "--tenant-id","00000000-0000-4000-8000-000000000099"],capture_output=True,text=True)
    if rejected:
        assert run.returncode and "Use an on-premises prefix" in run.stdout+run.stderr,run.stdout+run.stderr
        return
    assert run.returncode == 0, run.stdout+run.stderr
    return json.loads((work/"case.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]


def verify(graph,shared):
    def allof(t):
        return [resource for resource in graph if resource["type"].rsplit("/",1)[-1].lower()==t.lower()]
    def only(t):
        row,=allof(t)
        return row
    peers=allof("virtualNetworkPeerings")
    assert len(peers)==4 and all(p["properties"]["allowForwardedTraffic"] for p in peers)
    assert len([p for p in peers if p["properties"].get("useRemoteGateways")])==2
    assert len([p for p in peers if p["properties"].get("allowGatewayTransit")])==2
    app=only("sites")
    props=app["properties"]
    assert props["httpsOnly"] and props["publicNetworkAccess"]=="Disabled" and props["siteConfig"]["vnetRouteAllEnabled"]
    assert props["siteConfig"]["linuxFxVersion"]=="NODE|24-lts" and app["identity"]["type"]=="SystemAssigned"
    assert all(not c["properties"]["allow"] for c in allof("basicPublishingCredentialsPolicies"))
    assert len(allof("basicPublishingCredentialsPolicies"))==2 and only("serverfarms")["sku"]["name"]=="P1v3"
    settings={s["name"]:s["value"] for s in props["siteConfig"]["appSettings"]}
    assert base64.b64decode(settings["APP_SOURCE_B64"])==(ROOT/"app.cjs").read_bytes()
    subnets={s["name"].rsplit("/",1)[-1]:s for s in allof("subnets")}
    integration=subnets["app-integration"]
    assert integration["id"]==props["virtualNetworkSubnetId"] and integration["properties"]["delegations"][0]["properties"]["serviceName"]=="Microsoft.Web/serverFarms"
    route_table=only("routeTables")
    assert integration["properties"]["routeTable"]["id"]==route_table["id"]
    route,=route_table["properties"]["routes"]
    assert route["properties"]=={"addressPrefix":"10.91.0.0/25","nextHopType":"VirtualAppliance","nextHopIpAddress":HUB["firewallIp"]}
    zones={r["name"] for r in allof("privateDnsZones")}
    expected={"sites": ("pe-ingress",app["id"],"privatelink.azurewebsites.net"),
              "blob": ("pe-data",only("storageAccounts")["id"],"privatelink.blob.core.windows.net"),
              "vault": ("pe-data",only("vaults")["id"],"privatelink.vaultcore.azure.net"),
              "sqlServer": ("pe-data",only("servers")["id"],"privatelink.database.windows.net")}
    assert zones==(set() if shared else {entry[2] for entry in expected.values()})
    assert len(allof("virtualNetworkLinks"))==(8 if shared else 12)
    assert len(allof("privateEndpoints"))==len(allof("privateDnsZoneGroups"))==4
    for endpoint in allof("privateEndpoints"):
        conn,=endpoint["properties"]["privateLinkServiceConnections"]
        key,=conn["properties"]["groupIds"]
        subnet,resource_id,zone=expected[key]
        assert endpoint["properties"]["subnet"]["id"]==subnets[subnet]["id"] and conn["properties"]["privateLinkServiceId"]==resource_id
        group,=[g for g in allof("privateDnsZoneGroups") if g["id"].startswith(endpoint["id"]+"/")]
        config,=group["properties"]["privateDnsZoneConfigs"]
        assert config["properties"]["privateDnsZoneId"].endswith("/"+zone)
    for sn,source,ports in [("pe-ingress",BASE["onpremCidr"],["443"]),("pe-data",HUB["firewallIp"]+"/32",["443","1433"])]:
        assert subnets[sn]["properties"]["privateEndpointNetworkPolicies"]=="Enabled"
        nsg,=[n for n in allof("networkSecurityGroups") if n["id"]==subnets[sn]["properties"]["networkSecurityGroup"]["id"]]
        allow,deny=[r["properties"] for r in nsg["properties"]["securityRules"]]
        assert allow["access"]=="Allow" and allow["sourceAddressPrefix"]==source and allow["destinationPortRanges"]==ports
        assert deny["access"]=="Deny" and deny["sourceAddressPrefix"]=="*" and deny["priority"]>allow["priority"]
    assert all(only(kind)["properties"]["publicNetworkAccess"]=="Disabled" for kind in ["servers","vaults","storageAccounts"])
    assert only("servers")["properties"]["administrators"]["azureADOnlyAuthentication"] and only("connectionPolicies")["properties"]["connectionType"]=="Proxy"
    assert not only("storageAccounts")["properties"]["allowSharedKeyAccess"] and only("vaults")["properties"]["enableRbacAuthorization"]
    group=only("ruleCollectionGroups")
    assert group["id"].startswith(HUB["firewallPolicyId"]+"/") and group["properties"]["priority"]==450
    collection,=group["properties"]["ruleCollections"]
    assert collection["action"]["type"]=="Allow"
    https,sql=collection["rules"]
    assert https["sourceAddresses"]==sql["sourceAddresses"]==["10.90.0.0/26"]
    assert https["protocols"]==[{"protocolType":"Https","port":443}] and sql["protocols"]==[{"protocolType":"Mssql","port":1433}]
    assert len(https["targetFqdns"])==2 and len(sql["targetFqdns"])==1
    assert len(allof("roleAssignments"))==2 and len(allof("diagnosticSettings"))==1


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--bicep",default="bicep")
    args=p.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        work=Path(temp)
        subprocess.run([args.bicep,"build",str(ROOT/"bicep/main.bicep"),"--outfile",str(work/"main.json")],check=True)
        for shared in [False,True]:
            verify(snapshot(args.bicep,work,BASE|({"existingZoneGroup":"dns"} if shared else {})),shared)
        snapshot(args.bicep,work,BASE|{"onpremCidr":"0.0.0.0/0"},True)
        snapshot(args.bicep,work,BASE|{"hub":HUB|{"resolverIp":HUB["firewallIp"]}},True)
        print("Verified private ingress, gateway transit, four endpoint groups, data inspection, new and existing private zones, and two rejected input sets.")
