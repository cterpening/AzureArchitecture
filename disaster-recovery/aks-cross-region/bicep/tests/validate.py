"""Check both regional clusters, their pull identities, diagnostics and optional ingress."""
import argparse
import json
from pathlib import Path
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
    pool, = cluster["properties"]["agentPoolProfiles"]
    assert pool["count"] == "[parameters('systemNodeCount')]" and pool["vmSize"] == "[parameters('systemNodeSize')]"
    assert pool["availabilityZones"] == "[parameters('systemPoolZones')]" and pool["mode"] == "System"
    assert pool["osSKU"] == "AzureLinux3"
    assert cluster["properties"]["networkProfile"]["networkPluginMode"] == "overlay"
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
    print("Compiled template and deployment sample passed.")


if __name__ == "__main__":
    main()
