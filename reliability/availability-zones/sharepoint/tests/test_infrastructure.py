"""Snapshot the actual SharePoint farm host topology and private frontend."""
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
BASE = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups"

def run(cli):
    with tempfile.TemporaryDirectory() as folder:
        arm = Path(folder) / "farm.json"
        subprocess.run([cli, "build", str(ROOT / "main.bicep"), "--outfile", str(arm)], check=True)
        values = dict(prefix="sp", webSubnetId=BASE + "/net/providers/Microsoft.Network/virtualNetworks/farm/subnets/web",
                      appSubnetId=BASE + "/net/providers/Microsoft.Network/virtualNetworks/farm/subnets/app", frontendIp="10.0.2.4",
                      adminUsername="farmadmin", adminPassword="Mock-Only!F1xture",
                      logAnalyticsWorkspaceId=BASE + "/ops/providers/Microsoft.OperationalInsights/workspaces/log")
        state = snapshot(cli, arm, values, "farm")
        roles = state["outputs"]["hostRoles"]
        resources = state["predictedResources"]
        hosts = [r for r in resources if r["type"].lower() == "microsoft.compute/virtualmachines"]
        assert len(hosts) == 4
        for role in ("WebFrontEndWithDistributedCache", "ApplicationWithSearch"):
            assert {r["zones"][0] for r in hosts if roles[r["name"]] == r["tags"]["SharePointMinRole"] == role} == {"1","2"}
        nics = [r for r in resources if r["type"].lower() == "microsoft.network/networkinterfaces"]
        assert len(nics) == 4
        for nic in nics:
            config = nic["properties"]["ipConfigurations"][0]["properties"]
            web = "-web" in nic["name"]
            assert config["subnet"]["id"] == values["webSubnetId" if web else "appSubnetId"]
            assert bool(config.get("loadBalancerBackendAddressPools")) == web
            assert "publicIPAddress" not in config
        lb, = [r for r in resources if r["type"].lower() == "microsoft.network/loadbalancers"]
        assert lb["properties"]["loadBalancingRules"][0]["properties"]["backendPort"] == 443
        assert lb["properties"]["frontendIPConfigurations"][0]["properties"]["privateIPAddress"] == values["frontendIp"]
        try:
            snapshot(cli, arm, {**values, "zones":["1","1"]}, "invalid")
        except (ValueError, RuntimeError) as error:
            assert "Use two distinct zones" in str(error)
        else:
            raise AssertionError("Accepted two identical zones")
        print("Four private hosts in distinct role pairs; only the two WFE hosts receive HTTPS.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    run(parser.parse_args().bicep)
