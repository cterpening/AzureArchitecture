"""Evaluate Windows 365 network resource IDs, outbound NAT and service principal RBAC offline."""
import argparse
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = ROOT.parents[2] / "scripts" / "avm-bicep-batches"
sys.path.insert(0, str(SCRIPTS))
snapshot = runpy.run_path(str(SCRIPTS / "check.py"))["snapshot"]
PRINCIPAL = "00000000-0000-0000-0000-000000000002"


def main(cli):
    with tempfile.TemporaryDirectory() as folder:
        template = Path(folder) / "network.json"
        subprocess.run([cli, "build", str(ROOT / "network.bicep"), "--outfile", str(template)], check=True)
        for reader in [True, False]:
            params = {"windows365PrincipalId": PRINCIPAL, "assignSubscriptionReader": reader, "dnsServers": ["10.42.0.4"]}
            state = snapshot(cli, template, params, "reader" if reader else "shared")
            resources = state["predictedResources"]
            data = state["outputs"]["network"]
            assert data["subnetId"] == data["virtualNetworkId"] + "/subnets/snet-cloud-pc"
            assert data["virtualNetworkId"].startswith(data["resourceGroupId"] + "/providers/Microsoft.Network/")
            network, = [r for r in resources if r["type"].lower() == "microsoft.network/virtualnetworks"]
            subnet = network["properties"]["subnets"][0]["properties"]
            assert not subnet["defaultOutboundAccess"] and subnet["natGateway"]["id"].endswith("/nat-cloud-pc")
            assert network["properties"]["dhcpOptions"]["dnsServers"] == ["10.42.0.4"]
            nat, = [r for r in resources if r["type"].lower() == "microsoft.network/natgateways"]
            assert nat["properties"]["publicIpAddresses"][0]["id"].endswith("/pip-cloud-pc-egress")
            scopes = {r["properties"]["roleDefinitionId"].split("/")[-1]: r["id"].lower() for r in resources
                      if r["type"].lower() == "microsoft.authorization/roleassignments" and r["properties"]["principalId"] == PRINCIPAL}
            assert len(scopes) == (3 if reader else 2)
            assert scopes["7eabc9a4-85f7-4f71-b8ab-75daaccc1033"].startswith(data["virtualNetworkId"].lower() + "/providers/")
            assert scopes["1f135831-5bbe-4924-9016-264044c00788"].startswith(data["resourceGroupId"].lower() + "/providers/")
            assert ("acdd72a7-3385-48ef-bd42-f606fba81ae7" in scopes) == reader
            print(f"Scoped network and NIC roles, explicit subnet egress, DNS and subscription Reader managed={reader}.")


if __name__ == "__main__":
    args = argparse.ArgumentParser()
    args.add_argument("--bicep", default="bicep")
    main(args.parse_args().bicep)
