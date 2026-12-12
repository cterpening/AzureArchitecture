"""Evaluate both subscriptions and verify each circuit, table, next hop, appliance and workload connection."""
import argparse
import base64
import ipaddress
import json
from pathlib import Path
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
SUB="00000000-0000-4000-8000-000000000001"
WORK="00000000-0000-4000-8000-000000000002"
KEY=(ROOT.parents[2]/"scripts/fixtures/terraform-test.pub").read_text().strip()
PAIRS=[{role:f"/subscriptions/{SUB}/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/{i}-{role}/peerings/AzurePrivatePeering" for role in ["primary","backup"]} for i in range(4)]
BASE={"regions":["eastus2","westus2"],"name":"largewan"}
WAN={"circuitPeerings":PAIRS,"sshPublicKey":KEY,"workloadSubscriptionId":WORK}

def snapshot(cli,work,role,values,rejected=None):
    params=work/"case.bicepparam"
    params.write_text("using './"+role+".json'\n"+"".join(f"param {k} = json('{json.dumps(v)}')\n" for k,v in values.items()))
    run=subprocess.run([cli,"snapshot",str(params),"--mode","overwrite","--subscription-id",SUB if role=="wan" else WORK,
                        "--resource-group","rg-largewan-"+("connectivity" if role=="wan" else "workloads"),"--location","eastus2"],text=True,capture_output=True)
    if rejected:
        assert run.returncode and rejected.casefold() in (run.stderr+run.stdout).casefold(),run.stdout+run.stderr
        return
    assert run.returncode==0,run.stdout+run.stderr
    return json.loads((work/"case.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]

def verify(conn,spokes,count):
    def resources(graph,suffix):
        return [r for r in graph if r["type"].lower().endswith("/"+suffix.lower())]
    def one(graph,suffix,name):
        row,=[r for r in resources(graph,suffix) if r["name"]==name]
        return row
    vnets={v["id"]:v for v in resources(spokes,"virtualNetworks")}
    assert len(resources(spokes,"diagnosticSettings"))==len(vnets)
    reader,=resources(spokes,"userAssignedIdentities")
    reader_access,=resources(spokes,"roleAssignments")
    assert reader["id"] in reader_access["properties"]["principalId"] and reader_access["properties"]["roleDefinitionId"].endswith("/43d0d8ad-25c7-4714-9337-8ba259a9fe05")
    assert len(vnets)==4*count and len(resources(conn,"expressRouteConnections"))==8 and len(resources(conn,"virtualHubs"))==4
    assert len(resources(conn,"hubVirtualNetworkConnections"))==4*(count+1) and len(resources(conn,"diagnosticSettings"))==4
    for i in range(4):
        key="hub"+str(i+1)
        suffix="largewan-"+key
        aggregate=f"10.{i}.0.0/16"
        endpoint=f"10.65.{i}.4"
        hub=one(conn,"virtualHubs",suffix)
        assert hub["location"]==BASE["regions"][i//2] and hub["properties"]["hubRoutingPreference"]=="ExpressRoute"
        gateway=one(conn,"expressRouteGateways","er-"+suffix)
        assert gateway["properties"]["virtualHub"]["id"]==hub["id"] and gateway["properties"]["autoScaleConfiguration"]["bounds"]["min"]==2
        sec=one(conn,"hubVirtualNetworkConnections",suffix+"/to-security")
        sec_table=one(conn,"hubRouteTables",suffix+"/security")
        work=one(conn,"hubRouteTables",suffix+"/workload")
        default=one(conn,"hubRouteTables",suffix+"/defaultRouteTable")
        routing=sec["properties"]["routingConfiguration"]
        assert routing["associatedRouteTable"]["id"]==sec_table["id"] and routing["vnetRoutes"]["staticRoutesConfig"]["propagateStaticRoutes"] is False
        static,=routing["vnetRoutes"]["staticRoutes"]
        assert static["nextHopIpAddress"]==endpoint and set(static["addressPrefixes"])=={aggregate,"172.16.0.0/16","0.0.0.0/0"}
        assert routing["propagatedRouteTables"]=={"ids":[{"id":default["id"]}],"labels":["AllWorkloadSpokes",key+"SecuritySpokes"]}
        for table,ranges,labels in [(default,[aggregate],["default"]),(work,["0.0.0.0/0","172.16.0.0/16"],["AllWorkloadSpokes"])]:
            route,=table["properties"]["routes"]
            assert route["destinations"]==ranges and route["nextHop"]==sec["id"] and table["properties"]["labels"]==labels
        for role,weight in [("primary",200),("backup",100)]:
            c=one(conn,"expressRouteConnections",gateway["name"]+"/"+key+"-"+role)["properties"]
            assert c["routingWeight"]==weight and c["expressRouteCircuitPeering"]["id"]==PAIRS[i][role]
            assert c["routingConfiguration"]["associatedRouteTable"]["id"]==default["id"]
            assert [r["id"] for r in c["routingConfiguration"]["propagatedRouteTables"]["ids"]]==[default["id"],sec_table["id"]]
        for j in range(count):
            link=one(conn,"hubVirtualNetworkConnections",suffix+f"/to-{key}-{j+1:03d}")["properties"]
            target=vnets[link["remoteVirtualNetwork"]["id"]]
            assert link["enableInternetSecurity"] and link["routingConfiguration"]["associatedRouteTable"]["id"]==work["id"]
            assert link["routingConfiguration"]["propagatedRouteTables"]=={"ids":[{"id":sec_table["id"]}],"labels":["AllWorkloadSpokes","AllSecuritySpokes"]}
            prefix=list(ipaddress.ip_network(aggregate).subnets(new_prefix=25))[j]
            assert target["location"]==hub["location"] and target["properties"]["addressSpace"]["addressPrefixes"]==[str(prefix)]
            assert target["properties"]["subnets"][0]["properties"]["addressPrefix"]==str(next(prefix.subnets()))
        lb=one(conn,"loadBalancers","ilb-"+suffix)
        nva=one(conn,"virtualMachineScaleSets","nva-"+suffix)
        assert nva["identity"]["type"]=="SystemAssigned" and nva["zones"]==["1","2"] and nva["sku"]["capacity"]==2
        profile=nva["properties"]["virtualMachineProfile"]
        nic=profile["networkProfile"]["networkInterfaceConfigurations"][0]["properties"]
        assert nic["enableIPForwarding"] and nic["ipConfigurations"][0]["properties"]["loadBalancerBackendAddressPools"][0]["id"]==lb["id"]+"/backendAddressPools/inspectors"
        content=base64.b64decode(profile["osProfile"]["customData"]).decode()
        exact_policy=(ROOT/"inspection.nft").read_text().replace("__WORKLOAD__",aggregate).encode()
        assert base64.b64encode(exact_policy).decode() in content and "/usr/sbin/nft -f /etc/vwan-inspection.nft" in content
        front,=lb["properties"]["frontendIPConfigurations"]
        health,=lb["properties"]["probes"]
        rule,=lb["properties"]["loadBalancingRules"]
        assert front["properties"]["privateIPAddress"]==endpoint and health["properties"]["requestPath"]=="/ready"
        assert rule["properties"]["protocol"]=="All" and rule["properties"]["enableFloatingIP"] and rule["properties"]["frontendPort"]==rule["properties"]["backendPort"]==0
        assert sec["properties"]["remoteVirtualNetwork"]["id"]==one(conn,"virtualNetworks","security-"+suffix)["id"]

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep",default="bicep")
    cli=parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as temp:
        work=Path(temp)
        for role,p in [("wan","bicep"),("spokes","workload-spokes/bicep")]:
            subprocess.run([cli,"build",str(ROOT/p/"main.bicep"),"--outfile",str(work/(role+".json"))],check=True)
        subprocess.run([cli,"build",str(ROOT/"workload-spokes/bicep/spokes.bicep"),"--outfile",str(work/"batch.json")],check=True)
        expanded=snapshot(cli,work,"batch",dict(name="largewan",index=2,location="westus2",start=250,count=2,tags={},workspaceId=f"/subscriptions/{WORK}/resourceGroups/rg-largewan-workloads/providers/Microsoft.OperationalInsights/workspaces/log-largewan-workloads"))
        batch=[v for v in expanded if v["type"].endswith("/virtualNetworks")]
        assert [v["name"] for v in batch]==["vnet-largewan-hub3-251","vnet-largewan-hub3-252"]
        assert [v["properties"]["addressSpace"]["addressPrefixes"] for v in batch]==[["10.2.125.0/25"],["10.2.125.128/25"]]
        for count in [2,3]:
            case=BASE|{"spokesPerHub":count}
            verify(snapshot(cli,work,"wan",case|WAN),snapshot(cli,work,"spokes",case),count)
        snapshot(cli,work,"wan",BASE|WAN|{"circuitPeerings":PAIRS[:3]+[PAIRS[0]]},"eight dedicated")
        snapshot(cli,work,"wan",BASE|WAN|{"regions":["eastus2","eastus2"]},"distinct regions")
        snapshot(cli,work,"spokes",BASE|{"regions":["eastus2","eastus2"]},"distinct regions")
        print("Verified 4 hubs, 8 dedicated circuits, scoped propagation, HA inspection appliances and matching cross-subscription connections for 8 and 12 spokes, plus three rejected inputs.")
