"""Verify the Azure resources, ALB controller service account and the application's rendered Helm chart."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

import yaml

ROOT = Path(__file__).resolve().parents[1]
SUBSCRIPTION = "00000000-0000-0000-0000-000000000001"
GROUPS = {"tenant-a": "00000000-0000-0000-0000-000000000011", "tenant-b": "00000000-0000-0000-0000-000000000022"}
CONTROLLER_ID = "00000000-0000-0000-0000-000000000099"
EDGE = "edge-system"


def run(command, *, expect=True):
    result = subprocess.run(command, capture_output=True, text=True)
    assert (result.returncode == 0) == expect, (command, result.stdout, result.stderr)
    return result.stdout if expect else result.stderr


def snapshot(bicep, scratch):
    compiled = scratch / "main.json"
    run([bicep, "build", str(ROOT / "bicep/main.bicep"), "--outfile", str(compiled)])
    params = scratch / "main.bicepparam"
    params.write_text(f"using './main.json'\nparam adminGroupId = '{CONTROLLER_ID}'\n", encoding="utf-8")
    run([bicep, "snapshot", str(params), "--mode", "overwrite", "--subscription-id", SUBSCRIPTION,
         "--resource-group", "rg-tenant-gateway", "--location", "eastus2"])
    graph = json.loads((scratch / "main.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]

    def one(kind, name=None):
        item, = [r for r in graph if r["type"].lower().endswith("/" + kind.lower()) and
                 (not name or r["name"].split("/")[-1] == name)]
        return item

    aks = one("managedClusters")
    cfg = aks["properties"]
    assert cfg["apiServerAccessProfile"] == {"enablePrivateCluster": True, "enablePrivateClusterPublicFQDN": False}
    assert cfg["enableRBAC"] and cfg["disableLocalAccounts"] and cfg["aadProfile"]["adminGroupObjectIDs"] == [CONTROLLER_ID]
    assert cfg["oidcIssuerProfile"]["enabled"] and cfg["securityProfile"]["workloadIdentity"]["enabled"]
    assert cfg["networkProfile"]["networkPlugin"] == "azure" and cfg["networkProfile"]["networkPolicy"] == "calico"
    assert cfg["agentPoolProfiles"][0]["vnetSubnetID"] == one("subnets", "nodes")["id"]
    subnet = one("subnets", "gateway")
    assert subnet["properties"]["addressPrefix"] == "10.85.2.0/24"
    assert subnet["properties"]["delegations"][0]["properties"]["serviceName"] == "Microsoft.ServiceNetworking/trafficControllers"
    alb = one("trafficControllers")
    assert one("frontends")["id"] == alb["id"] + "/frontends/public"
    association = one("associations")
    assert association["id"].startswith(alb["id"]) and association["properties"]["subnet"]["id"] == subnet["id"]
    waf = one("ApplicationGatewayWebApplicationFirewallPolicies")
    assert waf["properties"]["policySettings"] == {"state": "Enabled", "mode": "Prevention"}
    assert waf["properties"]["managedRules"]["managedRuleSets"] == [{"ruleSetType": "Microsoft_DefaultRuleSet", "ruleSetVersion": "2.1"}]
    assert one("securityPolicies")["properties"]["wafPolicy"]["id"] == waf["id"]
    cred = one("federatedIdentityCredentials")
    controller = one("userAssignedIdentities", "id-tenant-gateway-alb")
    assert cred["id"].startswith(controller["id"] + "/") and cred["properties"]["audiences"] == ["api://AzureADTokenExchange"]
    assert cred["properties"]["subject"] == "system:serviceaccount:azure-alb-system:alb-controller-sa"
    arm = json.loads(compiled.read_text(encoding="utf-8-sig"))
    assert any("oidcissuerprofile.issuerurl" in str(r).lower() for r in arm["resources"] if r.get("type", "").endswith("federatedIdentityCredentials"))
    roles = [r for r in graph if r["type"].endswith("/roleAssignments")]
    assert any(r["id"].startswith(subnet["id"] + "/") and r["properties"]["roleDefinitionId"].endswith("4d97b98b-1d4f-4787-a291-c67834d212e7") for r in roles)
    assert any("/resourcegroups/rg-tenant-gateway-nodes/" in r["id"].lower() and r["properties"]["roleDefinitionId"].endswith("acdd72a7-3385-48ef-bd42-f606fba81ae7") for r in roles)
    assert any(r["properties"]["roleDefinitionId"].endswith("fbc52c3f-28ad-4303-a892-8a056630b8f1") for r in roles)
    settings = [r for r in graph if r["type"].lower().endswith("/diagnosticsettings")]
    assert {r["id"].split("/providers/Microsoft.Insights/")[0] for r in settings} == {aks["id"], alb["id"]}
    return alb["id"], waf["id"]


def manifests(helm, ids):
    cmd = [helm, "template", "ingress", str(ROOT / "chart"), "--namespace", EDGE, "--set-string",
           f"gatewayId={ids[0]},wafId={ids[1]}," + ",".join(f"tenants.{ns}.groupId={group}" for ns, group in GROUPS.items())]
    docs = list(yaml.safe_load_all(run(cmd)))
    assert all(d for d in docs)
    for setting, error in [("tenants.tenant-b.hostname=a.example.com", "distinct, non-wildcard"),
                           (f"tenants.tenant-b.groupId={GROUPS['tenant-a']}", "distinct Entra"),
                           ("tenants.tenant-b.tlsSecret=tenant-a-tls", "separate TLS Secret")]:
        assert error in run(cmd + ["--set-string", setting], expect=False)
    gateway, = [d for d in docs if d["kind"] == "Gateway"]
    assert gateway["metadata"]["annotations"]["alb.networking.azure.io/alb-id"] == ids[0]
    assert gateway["spec"]["gatewayClassName"] == "azure-alb-external"
    assert gateway["spec"]["addresses"] == [{"type": "alb.networking.azure.io/alb-frontend", "value": "public"}]
    assert not any(d["kind"] in ["ReferenceGrant", "ClusterRoleBinding"] for d in docs)
    for listener in gateway["spec"]["listeners"]:
        ns = listener["name"]
        entries = {d["kind"]: d for d in docs if d["metadata"].get("namespace") == ns}
        assert listener["protocol"] == "HTTPS" and listener["port"] == 443
        assert listener["allowedRoutes"]["namespaces"] == {"from": "Selector", "selector": {"matchLabels": {"kubernetes.io/metadata.name": ns}}}
        assert listener["tls"]["certificateRefs"] == [{"name": ns + "-tls"}]
        route = entries["HTTPRoute"]["spec"]
        assert route["parentRefs"] == [{"name": "shared", "namespace": EDGE, "sectionName": ns}]
        assert route["hostnames"] == [listener["hostname"]] and route["rules"][0]["backendRefs"] == [{"name": "app", "port": 80}]
        policy = entries["WebApplicationFirewallPolicy"]["spec"]
        assert policy["webApplicationFirewall"]["id"] == ids[1]
        assert policy["targetRef"] == {"group": "gateway.networking.k8s.io", "kind": "HTTPRoute", "name": "app", "namespace": ns}
        assert entries["NetworkPolicy"]["spec"]["ingress"] == [{"from": [{"ipBlock": {"cidr": "10.85.2.0/24"}}], "ports": [{"protocol": "TCP", "port": 8080}]}]
        assert entries["RoleBinding"]["subjects"][0]["name"] == GROUPS[ns]
    return docs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--helm", default="helm")
    parser.add_argument("--controller-chart", default="oci://mcr.microsoft.com/application-lb/charts/alb-controller")
    parser.add_argument("--kind-kubeconfig", type=Path, help="Run the traffic test in a disposable kind cluster with Envoy Gateway v1.10.1.")
    parser.add_argument("--openssl", default="openssl")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        ids = snapshot(args.bicep, work)
        docs = manifests(args.helm, ids)
        controller = run([args.helm, "template", "alb-controller", args.controller_chart, "--version", "1.13.1",
                          "--namespace", "alb-install", "--set", "albController.namespace=azure-alb-system",
                          "--set-string", f"albController.podIdentity.clientID={CONTROLLER_ID}"])
        sa, = [x for x in yaml.safe_load_all(controller) if x and x["kind"] == "ServiceAccount" and x["metadata"]["name"] == "alb-controller-sa"]
        assert (sa["metadata"]["namespace"], sa["metadata"]["annotations"]["azure.workload.identity/client-id"]) == ("azure-alb-system", CONTROLLER_ID)
        print("Verified Bicep cluster, gateway, WAF and delegated identity, the ALB controller chart, two tenant HTTPS routes and three rejected chart inputs.")
        if args.kind_kubeconfig:
            from exercise_routes import exercise
            exercise(work, args.kind_kubeconfig, docs, args.openssl)


if __name__ == "__main__":
    main()
