"""Exercise allowed and denied connections against the evaluated tier rules."""
import argparse
import ipaddress
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

ROOT=Path(__file__).resolve().parents[1]
TOOLS=ROOT.parents[3]/"scripts"/"avm-bicep-batches"
sys.path.insert(0,str(TOOLS))
snapshot=runpy.run_path(str(TOOLS/"check.py"))["snapshot"]

def allowed(rules, caller, dest, port):
    for rule in sorted(rules, key=lambda r:r["properties"]["priority"]):
        p=rule["properties"]
        if (p["direction"]=="Inbound" and p["protocol"]=="Tcp" and p["destinationPortRange"]==str(port)
                and ipaddress.ip_address(dest) in ipaddress.ip_network(p["destinationAddressPrefix"])
                and (p["sourceAddressPrefix"]=="*" or ipaddress.ip_address(caller) in ipaddress.ip_network(p["sourceAddressPrefix"]))):
            return p["access"]=="Allow"
    raise AssertionError("No rule covers this application listener")

def run(cli):
    with tempfile.TemporaryDirectory() as tmp:
        arm=Path(tmp)/"tiers.json"
        subprocess.run([cli,"build",str(ROOT/"main.bicep"),"--outfile",str(arm)],check=True)
        args=dict(name="plm",addressSpace="10.80.0.0/16",gatewayCidr="10.70.1.0/24",webCidr="10.80.1.0/24",enterpriseCidr="10.80.2.0/24",
                  databaseCidr="10.80.3.0/24",enterprisePort=19756,
                  logAnalyticsWorkspaceId="/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.OperationalInsights/workspaces/log")
        state=snapshot(cli,arm,args,"enabled")["predictedResources"]
        vnet,=[r for r in state if r["type"].lower().endswith("/virtualnetworks")]
        groups={r["id"].lower():r for r in state if r["type"].lower().endswith("/networksecuritygroups")}
        gateway,web,enterprise,db="10.70.1.4","10.80.1.4","10.80.2.4","10.80.3.4"
        edges={"web":(gateway,web,443), "enterprise":(web,enterprise,19756), "database":(enterprise,db,1433)}
        for subnet in vnet["properties"]["subnets"]:
            src,dst,port=edges.pop(subnet["name"])
            group=groups[subnet["properties"]["networkSecurityGroup"]["id"].lower()]
            rules=group["properties"]["securityRules"]
            assert allowed(rules,src,dst,port)
            assert all(not allowed(rules,other,dst,port) for other in (gateway,web,enterprise,db,"203.0.113.4") if other!=src)
        assert not edges and len(groups)==3
        assert len([r for r in state if r["type"].lower().endswith("/diagnosticsettings")])==3
        print("Three permitted and twelve denied listener paths matched the deployed subnet associations.")

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--bicep",default="bicep")
    run(parser.parse_args().bicep)
