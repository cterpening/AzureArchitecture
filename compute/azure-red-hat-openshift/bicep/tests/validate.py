"""Check ARO networking and worker sizing in Bicep's predicted Azure resources."""
import argparse
from ipaddress import ip_network
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

SOURCE = Path(__file__).resolve().parents[1] / "main.bicep"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temporary:
        work = Path(temporary)
        for source in SOURCE.parent.glob("*.bicep"):
            shutil.copyfile(source, work / source.name)
        hub = "/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/virtualNetworks/platform"
        finance = """param financialServices = {
          hub_vnet_id: 'HUBID'
          firewall_private_ip: '10.18.0.4'
          cluster_principal_id: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
          aro_provider_principal_id: 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
        }""".replace("HUBID", hub)
        for name, count, size, extra in (("default", 3, "Standard_D4s_v3", ""),
                                          ("sized", 6, "Standard_D8s_v5", "param workerCount = 6\nparam workerVmSize = 'Standard_D8s_v5'"),
                                          ("finance", 3, "Standard_D4s_v3", finance)):
            params = work / f"{name}.bicepparam"
            params.write_text("using './main.bicep'\nparam openShiftVersion = '4.20.1'\n"
                              "param spClientSecret = az.getSecret('00000000-0000-0000-0000-000000000001', 'test', 'fixture', 'unused')\n" + extra)
            subprocess.run([args.bicep, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "rg-lab",
                            "--location", "eastus", "--subscription-id", "00000000-0000-0000-0000-000000000001",
                            "--tenant-id", "00000000-0000-0000-0000-000000000002"], check=True, stdout=subprocess.DEVNULL)
            result = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not result["diagnostics"], result["diagnostics"]
            rows = result["predictedResources"]
            network, = [r["properties"] for r in rows if r["type"].lower() == "microsoft.network/virtualnetworks"]
            cluster, = [r["properties"] for r in rows if r["type"].lower() == "microsoft.redhatopenshift/openshiftclusters"]
            vnet, = map(ip_network, network["addressSpace"]["addressPrefixes"])
            pod = ip_network(cluster["networkProfile"]["podCidr"])
            service = ip_network(cluster["networkProfile"]["serviceCidr"])
            assert not (vnet.overlaps(pod) or vnet.overlaps(service) or pod.overlaps(service))
            subnets = {s["name"]: s["properties"] for s in network["subnets"]}
            master, worker = (ip_network(subnets[k]["addressPrefix"]) for k in ("snet-master", "snet-worker"))
            assert master.subnet_of(vnet) and worker.subnet_of(vnet) and not master.overlaps(worker)
            assert subnets["snet-master"]["privateLinkServiceNetworkPolicies"] == "Disabled"
            profile, = cluster["workerProfiles"]
            assert (profile["count"], profile["vmSize"]) == (count, size)
            private = name == "finance"
            assert cluster["apiserverProfile"]["visibility"] == ("Private" if private else "Public")
            assert cluster["ingressProfiles"][0]["visibility"] == ("Private" if private else "Public")
            if private:
                assert cluster["clusterProfile"]["fipsValidatedModules"] == "Enabled"
                assert cluster["networkProfile"]["outboundType"] == "UserDefinedRouting"
                route, = [r for r in rows if r["type"] == "Microsoft.Network/routeTables"]
                assert all(s["routeTable"]["id"] == route["id"] for s in subnets.values())
                assert route["properties"]["routes"][0]["properties"]["nextHopIpAddress"] == "10.18.0.4"
                peers = [r for r in rows if r["type"].endswith("/virtualNetworkPeerings")]
                assert len(peers) == 2 and any(r["id"].startswith(hub + "/") for r in peers)
                roles = [r for r in rows if r["type"] == "Microsoft.Authorization/roleAssignments"]
                assert len(roles) == 2 and all("/virtualNetworks/vnet-aro-dev/providers/" in r["id"] for r in roles)
    print("ARO networking, sizing and private financial workload scenarios passed.")


if __name__ == "__main__":
    main()
