"""Compile the identity companion and verify it matches the rendered Kubernetes workload."""

import argparse
import json
import subprocess
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from render import render


def verify(cli):
    arm = json.loads(
        subprocess.check_output(
            [cli, "build", str(ROOT / "bicep/main.bicep"), "--stdout"], text=True
        )
    )
    resources = arm["resources"]

    def one(suffix):
        (row,) = [r for r in resources if r["type"].endswith(suffix)]
        return row

    settings = json.loads((ROOT / "settings.example.json").read_text())
    objects = {r["kind"]: r for r in yaml.safe_load_all(render(settings))}
    account = objects["ServiceAccount"]["metadata"]
    f = one("federatedIdentityCredentials")["properties"]
    assert (
        f["subject"]
        == "system:serviceaccount:" + account["namespace"] + ":" + account["name"]
    )
    assert f["audiences"] == ["api://AzureADTokenExchange"]
    assert all(
        gate in f["issuer"]
        for gate in (
            "enablePrivateCluster",
            "workloadIdentity",
            "oidcIssuerProfile",
            "https://",
            "fail(",
        )
    )
    assert (
        account["annotations"]["azure.workload.identity/client-id"]
        == settings["FACTORY_CLIENT_ID"]
    )
    roles = {
        r["scope"]: r["properties"]["roleDefinitionId"]
        for r in resources
        if r["type"].endswith("Authorization/roleAssignments")
    }
    assert len(roles) == 2
    assert any(
        "Microsoft.Search/searchServices" in scope
        and "1407120a-92aa-4202-b7e9-c0e197c71c8f" in role
        for scope, role in roles.items()
    )
    assert any(
        "Microsoft.CognitiveServices/accounts" in scope
        and "5e0bd9bd-7b93-4f28-af87-19fc36ad61bd" in role
        for scope, role in roles.items()
    )
    history = one("sqlDatabases/containers")["properties"]["resource"]
    assert (
        history["partitionKey"]["paths"] == ["/conversation"]
        and history["defaultTtl"] == 3600
    )
    assert "/colls/" in one("sqlRoleAssignments")["properties"]["scope"]
    assert one("diagnosticSettings")["properties"]["logs"] == [
        {"category": "DataPlaneRequests", "enabled": True}
    ]
    template = objects["Deployment"]["spec"]["template"]
    assert (
        template["metadata"]["labels"]["azure.workload.identity/use"] == "true"
        and template["spec"]["serviceAccountName"] == account["name"]
    )
    assert template["spec"]["containers"][0]["image"] == settings["IMAGE"]
    assert objects["Service"]["spec"]["type"] == "ClusterIP"
    limits = objects["HorizontalPodAutoscaler"]["spec"]
    assert limits["minReplicas"] == 2 and limits["maxReplicas"] == 10
    for update in (
        {"IMAGE": "pilotregistry.azurecr.io/app:latest"},
        {"SEARCH_NAME": "untrusted.example"},
        {"FACTORY_CLIENT_ID": "example"},
        {"DIMENSIONS": 0},
    ):
        try:
            render(settings | update)
        except ValueError:
            continue
        raise AssertionError("Expected rejection for " + str(update.keys()))
    print(
        "Compiled resource scopes, AKS manifest and four invalid configuration profiles passed."
    )


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--bicep", default="bicep")
    verify(p.parse_args().bicep)
