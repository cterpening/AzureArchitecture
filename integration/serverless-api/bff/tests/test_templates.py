"""Evaluate the optional session API in both Bicep entry points without Azure credentials."""
import argparse
import json
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[2]
TOOLS = ROOT.parents[1] / "scripts" / "avm-bicep-batches" / "check.py"
sys.path.insert(0, str(TOOLS.parent))
SNAPSHOT = runpy.run_path(str(TOOLS))["snapshot"]
CONFIG = {
    "tenantId": "00000000-0000-0000-0000-000000000002",
    "clientId": "00000000-0000-0000-0000-000000000003",
    "scope": "api://test/profile.read", "publicOrigin": "https://gateway.example.test",
    "upstreamUrl": "https://api.example.test/profile",
    "vaultId": "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-vault/providers/Microsoft.KeyVault/vaults/bff-secrets",
    "vaultUrl": "https://bff-secrets.vault.azure.net/",
    "clientSecretName": "web-client-secret", "cookieKeyName": "cookie-key",
}


def verify(cli, variant):
    with tempfile.TemporaryDirectory() as directory:
        template = Path(directory) / "main.json"
        subprocess.run([cli, "build", str(ROOT / variant / "main.bicep"), "--outfile", str(template)], check=True)
        result = SNAPSHOT(cli, template, {"apimPublisherName": "Example", "apimPublisherEmail": "owner@example.test",
                                         "spaBff": CONFIG}, "configured")
        resources = result["predictedResources"]
        policies = {r["id"].split("/")[-3]: r["properties"]["value"] for r in resources
                    if "/apis/spa-bff/operations/" in r["id"] and r["id"].endswith("/policy")}
        sources = {file.stem: file.read_text().strip() for file in (ROOT / "bff" / "policies").glob("*.xml")}
        assert {key: value.strip() for key, value in policies.items()} == sources
        named = {r["id"].split("/")[-1]: r["properties"] for r in resources if "/namedvalues/bff-" in r["id"].lower()}
        assert len(named) == 7
        for key, secret in [("bff-client-secret", "web-client-secret"), ("bff-cookie-key", "cookie-key")]:
            assert named[key]["secret"] and named[key]["keyVault"]["secretIdentifier"] == CONFIG["vaultUrl"] + "secrets/" + secret
        api, = [r for r in resources if r["id"].lower().endswith("/apis/spa-bff")]
        spec = json.loads(api["properties"]["value"])
        assert {spec_op["operationId"] for path in spec["paths"].values() for spec_op in path.values()} == set(policies)
        role, = [r for r in resources if r["type"].lower() == "microsoft.authorization/roleassignments"
                 and CONFIG["vaultId"].lower() in r["id"].lower()]
        assert role["properties"]["roleDefinitionId"].endswith("/4633458b-17de-408a-b874-0445c86b69e6")
        assert "identity.principalId" in role["properties"]["principalId"]
        print(f"{variant}: six policies, seven named values and dedicated existing vault access.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    for variant in ["bicep", "AVM_Bicep"]:
        verify(cli, variant)
