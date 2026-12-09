"""Evaluate the default infrastructure and the released chat UI against the compiled Bicep."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
CLI = "bicep"


def snapshot(extra=""):
    with tempfile.TemporaryDirectory() as scratch:
        folder = Path(scratch)
        for src in ROOT.glob("*.bicep"):
            shutil.copyfile(src, folder / src.name)
        params = folder / "main.bicepparam"
        params.write_text((ROOT / params.name).read_text(encoding="utf-8") + "\n" + extra, encoding="utf-8")
        checked = subprocess.run([CLI, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                                  "--resource-group", "rg-test", "--subscription-id", "00000000-0000-0000-0000-000000000001"],
                                 text=True, capture_output=True)
        if checked.returncode:
            raise ValueError(checked.stderr)
        result = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        if result["diagnostics"]:
            raise ValueError(result["diagnostics"])
        return result["predictedResources"]


class Infrastructure(unittest.TestCase):
    def test_foundation(self):
        rows = snapshot()
        by_type = {r["type"]: r for r in rows}
        account = by_type["Microsoft.CognitiveServices/accounts"]
        self.assertEqual(account["kind"], "AIServices")
        self.assertTrue(account["properties"]["allowProjectManagement"])
        self.assertTrue(account["properties"]["disableLocalAuth"])
        project = by_type["Microsoft.CognitiveServices/accounts/projects"]
        self.assertEqual(project["identity"]["type"], "SystemAssigned")
        self.assertEqual(by_type["Microsoft.CognitiveServices/accounts/deployments"]["sku"]["name"], "Standard")
        self.assertFalse(by_type["Microsoft.ContainerRegistry/registries"]["properties"]["adminUserEnabled"])
        self.assertTrue(by_type["Microsoft.Search/searchServices"]["properties"]["disableLocalAuth"])
        self.assertIn("Microsoft.Insights/diagnosticSettings", by_type)
        self.assertNotIn("Microsoft.Web/sites", by_type)

    def test_conversation_staging_and_release(self):
        self.assertFalse(any(r["type"] == "Microsoft.Storage/storageAccounts" for r in snapshot()))
        staged = snapshot("param conversation = {}")
        self.assertFalse(any(r["type"] == "Microsoft.App/jobs" for r in staged))
        rows = snapshot("param conversation = { imageDigest: 'sha256:" + "a" * 64 + "', embeddingCapacity: 5 }")
        by_type = {r["type"]: r for r in rows}
        storage = by_type["Microsoft.Storage/storageAccounts"]["properties"]
        self.assertFalse(storage["allowBlobPublicAccess"] or storage["allowSharedKeyAccess"])
        containers = [r for r in rows if r["type"] == "Microsoft.Storage/storageAccounts/blobServices/containers"]
        self.assertEqual({r["name"].split("/")[-1] for r in containers}, {"recordings", "insights"})
        self.assertTrue(all(r["properties"]["publicAccess"] == "None" for r in containers))
        embedding = next(r for r in rows if r["type"].endswith("/deployments") and r["name"].endswith("call-embeddings"))
        self.assertEqual((embedding["sku"]["name"], embedding["sku"]["capacity"]), ("Standard", 5))
        job = by_type["Microsoft.App/jobs"]["properties"]
        self.assertEqual(job["configuration"]["scheduleTriggerConfig"]["cronExpression"], "0 2 * * *")
        container = job["template"]["containers"][0]
        self.assertTrue(container["image"].endswith("/conversation-worker@sha256:" + "a" * 64))
        self.assertEqual({e["name"] for e in container["env"]},
                         {"AZURE_CLIENT_ID", "SEARCH_ENDPOINT", "STORAGE_ENDPOINT", "OPENAI_ENDPOINT", "CONTENT_ENDPOINT",
                          "CALL_COMPLETION_DEPLOYMENT"})
        roles = {r["properties"]["roleDefinitionId"].split("/")[-1] for r in rows
                 if r["type"] == "Microsoft.Authorization/roleAssignments"}
        self.assertTrue({"a97b65f3-24c7-4388-baec-2e87135dc908", "5e0bd9bd-7b93-4f28-af87-19fc36ad61bd",
                         "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1", "ba92f5b4-2d11-453d-a403-e96b0029c9fe",
                         "8ebe5a00-799e-43f5-93ac-243d3dce84a7", "7f951dda-4ed3-4680-a7ca-43fe172d538d"} <= roles)

    def test_invalid_conversation_image(self):
        with self.assertRaisesRegex(ValueError, "sha256"):
            snapshot("param conversation = { imageDigest: 'latest' }")

    def test_release_requires_named_image(self):
        with self.assertRaisesRegex(ValueError, "release-specific"):
            snapshot("""param ui = {
  clientId: '00000000-0000-0000-0000-000000000003'
  imageTag: 'latest'
  secretUri: 'https://example-source.vault.azure.net/secrets/ui-login'
}""")

    def test_ui_and_agent_access(self):
        rows = snapshot("""param ui = {
  clientId: '00000000-0000-0000-0000-000000000003'
  imageTag: 'v1'
  secretUri: 'https://example-source.vault.azure.net/secrets/ui-login'
}
param agentPrincipalId = '00000000-0000-0000-0000-000000000004'
param enableMonitoring = false
""")
        by_type = {r["type"]: r for r in rows}
        self.assertNotIn("Microsoft.Insights/diagnosticSettings", by_type)
        site = by_type["Microsoft.Web/sites"]["properties"]
        self.assertTrue(site["httpsOnly"])
        self.assertTrue(site["siteConfig"]["acrUseManagedIdentityCreds"])
        self.assertEqual(site["siteConfig"]["linuxFxVersion"], "DOCKER|examplechat01acr.azurecr.io/chat-ui:v1")
        settings = {i["name"]: i["value"] for i in site["siteConfig"]["appSettings"]}
        self.assertEqual(settings["FOUNDRY_PROJECT_ENDPOINT"], "https://examplechat01ai.services.ai.azure.com/api/projects/chat")
        self.assertEqual(settings["ENTRA_LOGIN_SECRET"], "@Microsoft.KeyVault(SecretUri=https://example-source.vault.azure.net/secrets/ui-login)")
        auth = by_type["Microsoft.Web/sites/config"]["properties"]
        self.assertTrue(auth["globalValidation"]["requireAuthentication"])
        self.assertEqual(auth["identityProviders"]["azureActiveDirectory"]["registration"]["clientSecretSettingName"], "ENTRA_LOGIN_SECRET")
        grants = [r for r in rows if r["type"] == "Microsoft.Authorization/roleAssignments"]
        self.assertTrue(any(r["properties"]["principalId"] == "00000000-0000-0000-0000-000000000004" and
                            r["properties"]["roleDefinitionId"].endswith("1407120a-92aa-4202-b7e9-c0e197c71c8f") for r in grants))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args, rest = parser.parse_known_args()
    CLI = args.bicep
    unittest.main(argv=[__file__, *rest])
