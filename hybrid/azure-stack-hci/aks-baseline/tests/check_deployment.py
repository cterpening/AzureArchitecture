"""Evaluate the Azure Local cluster ARM graph and the exported logical network address reservation checks."""
import argparse
import json
from pathlib import Path
import subprocess
import sys
import tempfile
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from preflight import verify as verify_lan
EX=json.loads((ROOT/"example.tfvars.json").read_text())
SITE=EX["site"]
BASE=dict(name=EX["name"],location="eastus",site=dict(customLocationId=SITE["custom_location_id"],logicalNetworkId=SITE["logical_network_id"],subnet=SITE["subnet"]),
          kubernetesVersion="v1.32.4",adminGroupObjectId=EX["admin_group_object_id"],runtimePrincipalId=EX["runtime_principal_id"],
          sshPublicKey=(ROOT.parents[2]/"scripts/fixtures/terraform-test.pub").read_text().strip(),gitSource=EX["git_source"])

def snapshot(cli,work,values,reject=None):
    params=work/"case.bicepparam"
    params.write_text("using './main.json'\n"+"".join(f"param {k} = json('{json.dumps(v)}')\n" for k,v in values.items()))
    run=subprocess.run([cli,"snapshot",str(params),"--mode","overwrite","--subscription-id","00000000-0000-4000-8000-000000000001","--resource-group","rg-edgeaks-local","--location","eastus"],text=True,capture_output=True)
    if reject:
        assert run.returncode and reject.lower() in (run.stderr+run.stdout).lower(),run.stdout+run.stderr
        return
    assert run.returncode==0,run.stdout+run.stderr
    return json.loads((work/"case.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]

def verify(graph,count):
    def find(suffix):return [r for r in graph if r["type"].lower().endswith("/"+suffix.lower())]
    cluster,=find("connectedClusters")
    local,=find("provisionedClusterInstances")
    assert cluster["kind"]=="ProvisionedCluster" and cluster["identity"]["type"]=="SystemAssigned" and cluster["properties"]["aadProfile"]["enableAzureRBAC"]
    assert local["id"].startswith(cluster["id"]+"/providers/") and local["extendedLocation"]=={"type":"CustomLocation","name":SITE["custom_location_id"]}
    cfg=local["properties"]
    assert cfg["controlPlane"]=={"count":count,"vmSize":"Standard_A4_v2","controlPlaneEndpoint":{"hostIP":"192.168.70.8"}}
    assert cfg["agentPoolProfiles"]==[{"name":"workers","count":3,"osType":"Linux","vmSize":"Standard_A4_v2"}]
    assert cfg["networkProfile"]=={"networkPolicy":"calico","podCidr":"10.244.0.0/16","loadBalancerProfile":{"count":0}}
    assert cfg["cloudProviderProfile"]["infraNetworkProfile"]["vnetSubnetIds"]==[SITE["logical_network_id"]]
    assert cfg["linuxProfile"]["ssh"]["publicKeys"][0]["keyData"]==BASE["sshPublicKey"] and cfg["kubernetesVersion"]==BASE["kubernetesVersion"]
    roles=find("roleAssignments")
    assert len(roles)==2 and all(r["id"].startswith(cluster["id"]+"/providers/") and r["properties"]["principalId"]==BASE["adminGroupObjectId"] for r in roles)
    assert {r["properties"]["roleDefinitionId"].split("/")[-1] for r in roles}=={"8393591c-06b9-48a2-a542-1bd6b377f6a2","00493d72-78f6-4148-b6c5-d3ce8e4799dd"}
    extensions={r["properties"]["extensionType"].lower():r for r in find("extensions")}
    assert set(extensions)=={"microsoft.arcnetworking","microsoft.azuremonitor.containers","microsoft.policyinsights","microsoft.flux"} and all(r["id"].startswith(cluster["id"]+"/providers/") for r in extensions.values())
    assert extensions["microsoft.arcnetworking"]["properties"]["configurationSettings"]["k8sRuntimeFpaObjectId"]==BASE["runtimePrincipalId"]
    workspace,=find("workspaces")
    assert extensions["microsoft.azuremonitor.containers"]["properties"]["configurationSettings"]["logAnalyticsWorkspaceResourceID"]==workspace["id"]
    logs,=find("diagnosticSettings")
    assert logs["properties"]["workspaceId"]==workspace["id"] and {log["category"] for log in logs["properties"]["logs"]}=={"kube-apiserver","kube-audit-admin"}
    policy,=find("policyAssignments")
    assert policy["properties"]["parameters"]=={"effect":{"value":"Deny"},"namespaces":{"value":["local-baseline"]}}
    pool,=find("loadBalancers")
    assert pool["properties"]=={"addresses":["192.168.70.193-192.168.70.222"],"advertiseMode":"ARP","serviceSelector":{"app.kubernetes.io/part-of":"azure-local-baseline"}}
    sync,=find("fluxConfigurations")
    props=sync["properties"]
    assert props["gitRepository"]["repositoryRef"]=={"commit":BASE["gitSource"]["commit"]} and props["gitRepository"]["url"]==BASE["gitSource"]["url"]
    assert props["kustomizations"]["applications"]["path"]==BASE["gitSource"]["path"] and props["kustomizations"]["applications"]["prune"]

def preflight():
    props={"ipAllocationMethod":"Static","addressPrefix":SITE["subnet"],"ipPools":[{"start":"192.168.70.32","end":"192.168.70.100"}]}
    def exported(properties):
        return dict(id=SITE["logical_network_id"],extendedLocation={"name":SITE["custom_location_id"]},properties={"subnets":[{"properties":properties}]})
    assert verify_lan(exported(props),SITE,3,3)==("192.168.70.8","192.168.70.193-192.168.70.222")
    for wrong in [dict(ipAllocationMethod="Dynamic"),{"ipPools":[{"start":"192.168.70.8","end":"192.168.70.22"}]},
                  {"ipPools":[{"start":"192.168.70.190","end":"192.168.70.200"}]},{"ipPools":[{"start":"192.168.70.40","end":"192.168.70.42"}]},
                  {"routeTable":{"routes":[{"properties":{"nextHopIpAddress":"192.168.70.8"}}]}}]:
        try:verify_lan(exported(props|wrong),SITE,3,3)
        except ValueError:continue
        raise AssertionError(wrong)

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--bicep",default="bicep")
    cli=p.parse_args().bicep
    preflight()
    with tempfile.TemporaryDirectory() as tmp:
        work=Path(tmp)
        subprocess.run([cli,"build",str(ROOT/"bicep/main.bicep"),"--outfile",str(work/"main.json")],check=True)
        for count in (3,5):verify(snapshot(cli,work,BASE|{"controlPlanes":count}),count)
        snapshot(cli,work,BASE|{"site":BASE["site"]|{"subnet":"10.244.1.0/24"}},"separated /24 LAN")
        snapshot(cli,work,BASE|{"gitSource":BASE["gitSource"]|{"commit":"main"}},"immutable Git")
    print("Verified three- and five-member control planes, static L2 addresses, managed identity and RBAC, extensions, policy, GitOps and operational network reservations.")
