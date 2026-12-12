"""Evaluate the Bicep cluster, its route to the firewall, and the predicted egress rules."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


STARTER = Path(__file__).resolve().parents[1]


def verify(resources, hosts, monitoring, gpu_enabled):
    def by_type(kind):
        return [r for r in resources if r["type"].split("/")[-1] == kind]

    cluster, = by_type("managedClusters")
    props = cluster["properties"]
    assert props["apiServerAccessProfile"] == {"enablePrivateCluster": True, "enablePrivateClusterPublicFQDN": False}
    assert props["aadProfile"]["enableAzureRBAC"] and props["disableLocalAccounts"]
    profile = props["networkProfile"]
    assert (profile["networkPlugin"], profile["networkPluginMode"], profile["outboundType"]) == ("azure", "overlay", "userDefinedRouting")
    hub, spoke = sorted(by_type("virtualNetworks"), key=lambda v: v["name"])
    nodes, = spoke["properties"]["subnets"]
    node_prefix = nodes["properties"]["addressPrefix"]
    assert node_prefix == "10.61.1.0/24"
    assert props["agentPoolProfiles"][0]["vnetSubnetID"] == spoke["id"] + "/subnets/" + nodes["name"]
    if gpu_enabled:
        gpu, = by_type("agentPools")
        assert gpu["id"] == cluster["id"] + "/agentPools/gput4"
        pool = gpu["properties"]
        assert (pool["vmSize"], pool["mode"], pool["count"]) == ("Standard_NC4as_T4_v3", "User", 1)
        assert pool["gpuProfile"]["driver"] == "Install" and pool["osSKU"] == "Ubuntu"
        assert pool["vnetSubnetID"] == props["agentPoolProfiles"][0]["vnetSubnetID"]
        assert pool["nodeLabels"] == {"accelerator": "nvidia-gpu"} and pool["nodeTaints"] == ["nvidia.com/gpu=true:NoSchedule"]
    else:
        assert not by_type("agentPools")
    peers = by_type("virtualNetworkPeerings")
    assert {(p["id"].split("/virtualNetworkPeerings/")[0], p["properties"]["remoteVirtualNetwork"]["id"]) for p in peers} == {
        (hub["id"], spoke["id"]), (spoke["id"], hub["id"]),
    }
    assert all(p["properties"]["allowForwardedTraffic"] and p["properties"]["allowVirtualNetworkAccess"] for p in peers)

    table, = by_type("routeTables")
    assert nodes["properties"]["routeTable"]["id"] == table["id"] and table["properties"]["disableBgpRoutePropagation"]
    route, = table["properties"]["routes"]
    route = route["properties"]
    firewall, = by_type("azureFirewalls")
    assert (route["addressPrefix"], route["nextHopType"]) == ("0.0.0.0/0", "VirtualAppliance")
    assert firewall["id"] in route["nextHopIpAddress"] and route["nextHopIpAddress"].endswith(".ipConfigurations[0].properties.privateIPAddress]")
    ip_config, = firewall["properties"]["ipConfigurations"]
    public_ip, = by_type("publicIPAddresses")
    assert ip_config["properties"]["subnet"]["id"] == hub["id"] + "/subnets/AzureFirewallSubnet"
    assert ip_config["properties"]["publicIPAddress"]["id"] == public_ip["id"]
    assert public_ip["properties"]["publicIPAllocationMethod"] == "Static"

    identity, = by_type("userAssignedIdentities")
    assert set(cluster["identity"]["userAssignedIdentities"]) == {identity["id"]}
    roles = by_type("roleAssignments")
    assert {r["id"].split("/providers/Microsoft.Authorization")[0] for r in roles} == {spoke["id"], table["id"]}
    assert all(r["properties"]["roleDefinitionId"].endswith("/4d97b98b-1d4f-4787-a291-c67834d212e7")
               and identity["id"] in r["properties"]["principalId"] for r in roles)

    policy, = by_type("firewallPolicies")
    group, = by_type("ruleCollectionGroups")
    assert firewall["properties"]["firewallPolicy"]["id"] == policy["id"] and group["id"].startswith(policy["id"] + "/ruleCollectionGroups/")
    collection, = group["properties"]["ruleCollections"]
    assert collection["action"]["type"] == "Allow"
    rules = {rule["name"]: rule for rule in collection["rules"]}
    expected_rules = {"aks-platform"}
    if hosts:
        expected_rules.add("workload-https")
    if gpu_enabled:
        expected_rules.add("gpu-driver-https")
        driver = rules["gpu-driver-https"]
        assert set(driver["targetFqdns"]) == {"nvidia.github.io", "us.download.nvidia.com", "download.docker.com"}
        assert driver["protocols"] == [{"protocolType": "Https", "port": 443}]
    assert set(rules) == expected_rules
    assert all(rule["ruleType"] == "ApplicationRule" and rule["sourceAddresses"] == [node_prefix] for rule in rules.values())
    platform = rules["aks-platform"]
    assert platform["fqdnTags"] == ["AzureKubernetesService"] and not platform.get("targetFqdns")
    assert {(p["protocolType"], p["port"]) for p in platform["protocols"]} == {("Http", 80), ("Https", 443)}
    if hosts:
        workload = rules["workload-https"]
        assert workload["targetFqdns"] == hosts and not workload.get("fqdnTags")
        assert workload["protocols"] == [{"protocolType": "Https", "port": 443}]
        assert "unlisted.example.com" not in workload["targetFqdns"]

    if monitoring:
        diagnostics, = by_type("diagnosticSettings")
        workspace, = by_type("workspaces")
        assert diagnostics["id"].startswith(firewall["id"] + "/providers/Microsoft.Insights/")
        assert diagnostics["properties"]["logAnalyticsDestinationType"] == "Dedicated"
        assert diagnostics["properties"]["workspaceId"] == workspace["id"]
        assert diagnostics["properties"]["logs"] == [{"category": "AZFWApplicationRule", "enabled": True}]
    else:
        assert not by_type("diagnosticSettings") and not by_type("workspaces")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        template = work / "template.json"
        params = work / "egress.bicepparam"
        subprocess.run([args.bicep, "build", str(STARTER / "bicep/main.bicep"), "--outfile", str(template)], check=True)
        command = [args.bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                   "--resource-group", "test", "--subscription-id", "00000000-0000-0000-0000-000000000001"]
        for hosts, monitoring, gpu in [([], True, False), (["api.example.com"], False, False), ([], True, True)]:
            values = "" if not hosts else "param workloadHttpsHosts = ['api.example.com']\nparam enableMonitoring = false\n"
            if gpu:
                values += "param enableGpuInference = true\n"
            params.write_text("using './template.json'\n" + values, encoding="utf-8")
            subprocess.run(command, check=True)
            predicted = json.loads((work / "egress.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]
            verify(predicted, hosts, monitoring, gpu)
        silk = "param silkPlacementConfig = {sourceSqlIp:'10.91.2.4', cloneSqlIp:'10.91.3.4', zone:'2'}"
        params.write_text("using './template.json'\n" + silk, encoding="utf-8")
        subprocess.run(command, check=True)
        predicted = json.loads((work / "egress.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]
        pool, = [r["properties"] for r in predicted if r["type"].endswith("/agentPools")]
        assert pool["availabilityZones"] == ["2"] and pool["nodeLabels"] == {"workload": "silk-inference"}
        group, = [r["properties"] for r in predicted if r["type"].endswith("/ruleCollectionGroups")]
        pairs = {r["action"]["type"]: r["rules"][0] for r in group["ruleCollections"] if r["name"].startswith("silk-")}
        for action, ip in (("Deny", "10.91.2.4"), ("Allow", "10.91.3.4")):
            assert pairs[action]["destinationAddresses"] == [ip] and pairs[action]["destinationPorts"] == ["1433"]
        route, = [r for r in predicted if r["type"].endswith("/routeTables")]
        assert {r["properties"]["addressPrefix"] for r in route["properties"]["routes"]} == {"0.0.0.0/0", "10.91.2.4/32", "10.91.3.4/32"}
        params.write_text("using './template.json'\n" + silk.replace("10.91.3.4", "10.91.2.4"), encoding="utf-8")
        rejected = subprocess.run(command, capture_output=True, text=True)
        assert rejected.returncode and "different private" in rejected.stdout + rejected.stderr
        for invalid in ["*.example.com", "api..example.com", "Api.example.com"]:
            params.write_text(f"using './template.json'\nparam workloadHttpsHosts = ['{invalid}']\n", encoding="utf-8")
            result = subprocess.run(command, capture_output=True, text=True)
            assert result.returncode and "Supply exact lowercase DNS hostnames" in result.stderr + result.stdout, invalid
    print("Verified platform and workload egress, routing, monitoring and hostname validation.")


if __name__ == "__main__":
    main()
