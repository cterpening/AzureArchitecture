"""Evaluate both Azure deployments and the Kubernetes ingress path before running the local TLS exercise."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile
import yaml

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"
NAMESPACE = "app-origin"
EDGE_HOST = "shop.example.test"
ORIGIN_HOST = "origin.example.test"


def run(cmd, *, failed=None):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if failed:
        assert r.returncode and failed in r.stdout + r.stderr, (r.stdout, r.stderr)
    else:
        assert r.returncode == 0, (cmd, r.stdout, r.stderr)
    return r.stdout


def snap(cli, work, part, values, error=None):
    template = work / f"{part}.json"
    if not template.exists():
        run([cli, "build", str(ROOT / part / "bicep/main.bicep"), "--outfile", str(template)])
    params = work / f"{part}.bicepparam"
    params.write_text(f"using './{part}.json'\n" + "".join(f"param {k} = json('{json.dumps(v)}')\n" for k, v in values.items()), encoding="utf-8")
    run([cli, "snapshot", str(params), "--mode", "overwrite", "--subscription-id", SUB,
         "--resource-group", "rg-" + part, "--location", "eastus2"], failed=error)
    if not error:
        return json.loads((work / f"{part}.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]


def one(items, kind):
    found, = [x for x in items if x["type"].split("/")[-1].lower() == kind.lower()]
    return found


def infrastructure(cli, work):
    cluster = snap(cli, work, "cluster", {"adminGroupId": "00000000-0000-0000-0000-000000000011"})
    aks = one(cluster, "managedClusters")
    cfg = aks["properties"]
    assert cfg["apiServerAccessProfile"]["enablePrivateCluster"] and cfg["apiServerAccessProfile"]["enableVnetIntegration"] and cfg["disableLocalAccounts"]
    vnet = one(cluster, "virtualNetworks")
    subnets = {s["name"]: s["properties"] for s in vnet["properties"]["subnets"]}
    assert cfg["apiServerAccessProfile"]["subnetId"] == vnet["id"] + "/subnets/api-server"
    assert subnets["api-server"]["delegations"][0]["properties"]["serviceName"] == "Microsoft.ContainerService/managedClusters"
    assert subnets["ingress"]["addressPrefix"] == "10.77.2.0/24"
    assert subnets["privatelink"]["addressPrefix"] == "10.77.3.0/24" and subnets["privatelink"]["privateLinkServiceNetworkPolicies"] == "Disabled"
    for pool in cfg["agentPoolProfiles"]:
        assert pool["vnetSubnetID"] == vnet["id"] + "/subnets/" + pool["name"]
        assert subnets[pool["name"]]["natGateway"]["id"] == one(cluster, "natGateways")["id"]
    assert cfg["networkProfile"]["outboundType"] == "userAssignedNATGateway"
    assert one(cluster, "roleAssignments")["id"].startswith(vnet["id"] + "/")
    pls_name = "pls-private-origin"
    pls_id = f"/subscriptions/{SUB}/resourceGroups/{cfg['nodeResourceGroup']}/providers/Microsoft.Network/privateLinkServices/{pls_name}"
    values = {"nameSuffix": "testing", "listenerHost": EDGE_HOST, "originHostname": ORIGIN_HOST, "privateLinkServiceId": pls_id,
              "privateLinkRegion": "eastus2", "certificateIdentityId": f"/subscriptions/{SUB}/resourceGroups/certs/providers/Microsoft.ManagedIdentity/userAssignedIdentities/reader",
              "certificateResourceId": f"/subscriptions/{SUB}/resourceGroups/certs/providers/Microsoft.KeyVault/vaults/afdtls/secrets/listener"}
    edge = snap(cli, work, "edge", values)
    profile = one(edge, "profiles")
    assert profile["sku"]["name"] == "Premium_AzureFrontDoor" and values["certificateIdentityId"] in profile["identity"]["userAssignedIdentities"]
    origin = one(edge, "origins")["properties"]
    assert origin["hostName"] == origin["originHostHeader"] == ORIGIN_HOST and origin["enforceCertificateNameCheck"]
    link = origin["sharedPrivateLinkResource"]
    assert link["privateLink"]["id"] == pls_id and link["privateLinkLocation"] == "eastus2" and not link.get("groupId")
    domain = one(edge, "customDomains")
    assert domain["properties"]["hostName"] == EDGE_HOST and domain["properties"]["tlsSettings"]["secret"]["id"] == one(edge, "secrets")["id"]
    route = one(edge, "routes")["properties"]
    assert route["forwardingProtocol"] == "HttpsOnly" and route["linkToDefaultDomain"] == "Disabled" and route["customDomains"] == [{"id": domain["id"]}]
    group = one(edge, "originGroups")["properties"]
    assert group["healthProbeSettings"]["probeProtocol"] == "Https" and group["healthProbeSettings"]["probePath"] == "/health"
    waf = one(edge, "frontDoorWebApplicationFirewallPolicies")
    assert waf["properties"]["policySettings"]["mode"] == "Prevention"
    policy = one(edge, "securityPolicies")["properties"]["parameters"]
    assert domain["id"] in [d["id"] for d in policy["associations"][0]["domains"]] and policy["wafPolicy"]["id"] == waf["id"]
    snap(cli, work, "edge", values | {"privateLinkServiceId": pls_id.replace("privateLinkServices", "loadBalancers")}, "Private Link Service resource ID")
    snap(cli, work, "edge", values | {"originHostname": EDGE_HOST}, "distinct origin TLS hostname")
    return pls_name


def chart(helm, name):
    args = [helm, "template", "origin", str(ROOT / "chart"), "--namespace", NAMESPACE, "--set-string", f"originHostname={ORIGIN_HOST},privateLinkServiceName={name}"]
    docs = list(yaml.safe_load_all(run(args)))
    data = {r["kind"]: r for r in docs}
    service = data["EnvoyProxy"]["spec"]["provider"]["kubernetes"]["envoyService"]
    assert service["type"] == "LoadBalancer" and service["externalTrafficPolicy"] == "Local" and service["loadBalancerSourceRanges"] == ["10.77.3.0/24"]
    tags = {k.split("/")[-1]: v for k, v in service["annotations"].items()}
    assert tags["azure-load-balancer-internal"] == tags["azure-pls-create"] == "true" and tags["azure-load-balancer-internal-subnet"] == "ingress"
    assert tags["azure-pls-name"] == name and tags["azure-pls-ip-configuration-subnet"] == "privatelink" and "azure-pls-auto-approval" not in tags
    assert tags["azure-pls-visibility"] == "*" and tags["azure-pls-ip-configuration-ip-address-count"] == "2"
    listener, = data["Gateway"]["spec"]["listeners"]
    assert listener["hostname"] == ORIGIN_HOST and listener["protocol"] == "HTTPS" and listener["tls"]["certificateRefs"] == [{"name": "origin-listener-tls"}]
    route = data["HTTPRoute"]["spec"]
    assert route["hostnames"] == [ORIGIN_HOST] and route["rules"][0]["backendRefs"] == [{"name": "workload", "port": 443}]
    tls = data["BackendTLSPolicy"]["spec"]
    assert tls["targetRefs"] == [{"group": "", "kind": "Service", "name": "workload", "sectionName": "https"}]
    assert tls["validation"]["hostname"] == f"workload.{NAMESPACE}.svc.cluster.local" and tls["validation"]["caCertificateRefs"][0]["name"] == "workload-ca"
    assert data["Service"]["spec"]["type"] == "ClusterIP" and data["Deployment"]["spec"]["replicas"] == 2
    run(args + ["--set-string", "listenerSecret=workload-tls"], failed="separate origin and workload TLS")
    return docs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--helm", default="helm")
    parser.add_argument("--kind-kubeconfig", type=Path)
    parser.add_argument("--openssl", default="openssl")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        docs = chart(args.helm, infrastructure(args.bicep, work))
        print("Verified private AKS and Front Door graphs, cross-deployment PLS ID, WAF, TLS names and Helm gateway/backend trust.")
        if args.kind_kubeconfig:
            from exercise_tls import exercise
            exercise(work, args.kind_kubeconfig, docs, args.openssl)


if __name__ == "__main__":
    main()
