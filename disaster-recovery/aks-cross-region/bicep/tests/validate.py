"""Check both regional clusters, their pull identities, diagnostics and optional ingress."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]

def verify(template, sample):
    params = template["parameters"]
    assert params["deployClusters"]["defaultValue"] is False and sample["deployClusters"]["value"] is True
    assert params["systemNodeCount"]["defaultValue"] == sample["systemNodeCount"]["value"] == 3
    regions = template["variables"]["regions"]
    assert regions == [{"role": "primary", "location": "[parameters('locationPrimary')]"},
                       {"role": "secondary", "location": "[parameters('locationSecondary')]"}]
    assert sample["locationPrimary"]["value"] != sample["locationSecondary"]["value"]
    res = template["resources"]
    for key in ["clusters", "registryPull", "clusterDiagnostics"]:
        assert res[key]["condition"] == "[parameters('deployClusters')]"
        assert res[key]["copy"]["count"] == "[length(variables('regions'))]"
    cluster = res["clusters"]
    assert cluster["type"] == "Microsoft.ContainerService/managedClusters"
    assert "variables('regions')[copyIndex()].role" in cluster["name"]
    assert cluster["location"] == "[variables('regions')[copyIndex()].location]"
    assert cluster["identity"]["type"] == "UserAssigned" and "uid" in cluster["dependsOn"]
    pull = res["registryPull"]
    props = pull["properties"]
    assert any("clusters[" in d for d in pull["dependsOn"]) and "registryAuthorization" in pull["dependsOn"]
    assert "identityProfile.kubeletidentity.objectId" in props["parameters"]["kubeletPrincipalId"]["value"]
    assert "roleAssignmentMode" in props["parameters"]["useAbac"]["value"]
    assert "'AbacRepositoryPermissions'" in props["parameters"]["useAbac"]["value"]
    nested = props["template"]
    role, = [a for a in nested["resources"] if a["type"] == "Microsoft.Authorization/roleAssignments"]
    assert "Microsoft.ContainerRegistry/registries" in role["scope"]
    assert role["properties"]["principalId"] == "[parameters('kubeletPrincipalId')]"
    definition = nested["variables"]["roleDefinitionId"]
    assert "if(parameters('useAbac'), 'b93aa761-3e63-49ed-ac28-beffa264f7ac', '7f951dda-4ed3-4680-a7ca-43fe172d538d')" in definition
    diag = res["clusterDiagnostics"]
    assert "copyIndex()" in diag["scope"] and "Microsoft.ContainerService/managedClusters" in diag["scope"]
    assert "Microsoft.OperationalInsights/workspaces" in diag["properties"]["workspaceId"]
    assert {log["category"] for log in diag["properties"]["logs"] if log["enabled"]} == {"kube-apiserver", "kube-controller-manager"}
    routes = res["routes"]
    assert "parameters('deployClusters')" in routes["condition"] and "parameters('ingressTargets')" in routes["condition"]
    assert routes["copy"]["count"] == "[length(variables('regions'))]"
    assert routes["properties"]["priority"] == "[add(copyIndex(), 1)]"
    assert "parameters('ingressTargets').primary" in routes["properties"]["target"]
    assert "parameters('ingressTargets').secondary" in routes["properties"]["target"]


def snapshot(cli, dest, name, params, expected_error=None):
    (dest / "case.json").write_text(json.dumps(params), encoding="utf-8")
    param_file = dest / f"{name}.bicepparam"
    lines = ["using './main.bicep'", *(f"param {key} = loadJsonContent('./case.json', '$.{key}')" for key in params)]
    param_file.write_text("\n".join(lines), encoding="utf-8")
    result = subprocess.run([cli, "snapshot", str(param_file), "--mode", "overwrite", "--resource-group", "rg-lab",
                             "--location", "eastus", "--subscription-id", "00000000-0000-0000-0000-000000000001",
                             "--tenant-id", "00000000-0000-0000-0000-000000000002"], capture_output=True, text=True)
    if expected_error:
        assert result.returncode and expected_error in result.stderr, result.stderr
        return
    assert result.returncode == 0, result.stderr
    return json.loads(param_file.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]


def verify_scenarios(cli, dest):
    for source in ROOT.glob("*.bicep"):
        shutil.copyfile(source, dest / source.name)
    alias_type = "Microsoft.Network/privateDnsZones/CNAME"
    cluster_type = "Microsoft.ContainerService/managedClusters"
    route_type = "Microsoft.Network/trafficManagerProfiles/externalEndpoints"
    for name, slot in [("foundation", None), ("clusters", None), ("promotion", "green"), ("rollback", "blue")]:
        params = {} if name == "foundation" else {"deployClusters": True}
        versions = {"blue": "1.35.8", "green": "1.36.4"}
        if slot:
            params.update(clusterVersions=versions, ingressTargets={"primary": "east.example.org", "secondary": "west.example.org"},
                          systemNodeCount=2, systemNodeSize="Standard_D2s_v3", systemPoolZones=["1", "2"],
                          releaseDns={"zone": "apps.example.test", "dnsResourceGroup": "rg-dns", "recordName": "api",
                                      "blueTarget": "blue.apps.example.test", "greenTarget": "green.apps.example.test",
                                      "activeSlot": slot})
        rows = snapshot(cli, dest, name, params)
        clusters = {r["name"]: r["properties"] for r in rows if r["type"] == cluster_type}
        aliases = [r for r in rows if r["type"] == alias_type]
        routes = [r["properties"] for r in rows if r["type"].lower() == route_type.lower()]
        if name == "foundation":
            assert not clusters and not aliases and not routes
            continue
        assert len(clusters) == 2
        for region, color in (("primary", "blue"), ("secondary", "green")):
            props = clusters[f"aks-aks-dr-{region}-dev"]
            pool, = props["agentPoolProfiles"]
            assert props["enableRBAC"] and props["networkProfile"]["networkPluginMode"] == "overlay"
            assert pool["osSKU"] == "AzureLinux3" and pool["mode"] == "System"
            assert pool["count"] == params.get("systemNodeCount", 3)
            assert pool["vmSize"] == params.get("systemNodeSize", "Standard_D4s_v3")
            assert pool["availabilityZones"] == params.get("systemPoolZones", ["1", "2", "3"])
            if slot:
                assert props["kubernetesVersion"] == pool["orchestratorVersion"] == versions[color]
            else:
                assert "kubernetesVersion" not in props and "orchestratorVersion" not in pool
        if slot:
            alias, = aliases
            assert alias["id"].endswith("/resourceGroups/rg-dns/providers/Microsoft.Network/privateDnsZones/apps.example.test/CNAME/api")
            assert alias["properties"]["cnameRecord"]["cname"] == f"{slot}.apps.example.test"
            assert alias["properties"]["ttl"] == 30 and alias["properties"]["metadata"]["ManagedBy"] == "Bicep"
            assert {r["priority"]: r["target"] for r in routes} == {1: "east.example.org", 2: "west.example.org"}
        else:
            assert not aliases and not routes
    cycle = {"zone": "apps.example.test", "dnsResourceGroup": "rg-dns", "recordName": "api", "activeSlot": "blue",
             "blueTarget": "api.apps.example.test", "greenTarget": "green.apps.example.test"}
    snapshot(cli, dest, "alias_cycle", {"releaseDns": cycle}, "Use three different lowercase DNS names")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as temporary:
        dest = Path(temporary)
        for command, source, output in [("build", "main.bicep", "main.json"),
                                        ("build-params", "main.bicepparam", "params.json")]:
            subprocess.run([cli, command, str(ROOT / source), "--no-restore", "--outfile", str(dest / output)], check=True)
        template = json.loads((dest / "main.json").read_text(encoding="utf-8-sig"))
        sample = json.loads((dest / "params.json").read_text(encoding="utf-8-sig"))["parameters"]
        verify(template, sample)
        verify_scenarios(cli, dest)
    print("Compiled template, sample, four deployment scenarios and rejection of a DNS cycle passed.")


if __name__ == "__main__":
    main()
