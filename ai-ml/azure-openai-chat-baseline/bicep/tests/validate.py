"""Exercise the subscription template and its nested modules with the offline Bicep evaluator."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SUBSCRIPTION = "00000000-0000-0000-0000-000000000001"


class ChatInfrastructure(unittest.TestCase):
    cli = "bicep"

    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.work = Path(temporary.name)
        for source in ROOT.glob("*.bicep"):
            shutil.copyfile(source, self.work / source.name)

    def snapshot(self, inputs):
        (self.work / "inputs.json").write_text(json.dumps(inputs), encoding="utf-8")
        params = self.work / "case.bicepparam"
        params.write_text("using './main.bicep'\n" + "\n".join(
            f"param {name} = loadJsonContent('inputs.json', '$.{name}')" for name in inputs
        ), encoding="utf-8")
        return self.evaluate(params)

    def evaluate(self, params):
        subprocess.run([self.cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus",
                        "--subscription-id", SUBSCRIPTION], check=True)
        result = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        self.assertEqual(result["diagnostics"], [])
        self.resources = result["predictedResources"]
        return result["outputs"]

    def resources_of(self, kind):
        return [r for r in self.resources if r["type"] == kind]

    def one(self, kind):
        resources = self.resources_of(kind)
        self.assertEqual(len(resources), 1, kind)
        return resources[0]

    def test_existing_parameters_create_only_the_group(self):
        example = json.loads((ROOT / "parameters.example.json").read_text(encoding="utf-8-sig"))
        inputs = {k: v["value"] for k, v in example["parameters"].items()}
        outputs = self.snapshot(inputs)
        self.assertEqual(len(self.resources), 1)
        group = self.one("Microsoft.Resources/resourceGroups")
        self.assertEqual(outputs["resourceGroupName"], group["name"])
        self.assertEqual(group["tags"], {"Project": "openai-chat", "Environment": "dev",
                                        "ManagedBy": "Bicep", "CostCenter": "Engineering"})
        self.assertEqual(outputs["appHostname"], "")

    def test_private_workload_example(self):
        sample = self.work / "workload.bicepparam"
        shutil.copyfile(ROOT / sample.name, sample)
        self.evaluate(sample)
        deployments = self.resources_of("Microsoft.CognitiveServices/accounts/deployments")
        models = {d["name"].split("/")[-1]: d for d in deployments}
        self.assertEqual(set(models), {"chat-regional", "embedding-regional"})
        self.assertEqual(models["chat-regional"]["properties"]["model"]["name"], "gpt-4o")
        self.assertEqual(models["embedding-regional"]["properties"]["model"]["name"], "text-embedding-3-large")
        self.assertTrue(all(d["sku"]["name"] == "Standard" for d in deployments))

        app = self.one("Microsoft.Web/sites")
        app_props = app["properties"]
        self.assertEqual(app["identity"]["type"], "SystemAssigned")
        self.assertTrue(app_props["httpsOnly"])
        self.assertTrue(app_props["virtualNetworkSubnetId"].endswith("/subnets/app-integration"))
        config = app_props["siteConfig"]
        self.assertEqual(config["healthCheckPath"], "/health")
        self.assertNotIn("DOCUMENT_EXPORT_AUDIENCE", {s["name"] for s in config["appSettings"]})
        self.assertFalse(any(r["name"].endswith("/generated-documents") for r in self.resources_of("Microsoft.Storage/storageAccounts/blobServices/containers")))
        settings = {item["name"]: item["value"] for item in config["appSettings"]}
        self.assertEqual(settings["AZURE_OPENAI_MODEL_NAME"], "gpt-4o")
        self.assertEqual(settings["AZURE_OPENAI_DEPLOYMENT_NAME"], "chat-regional")
        self.assertEqual(settings["AZURE_OPENAI_EMBEDDING_DEPLOYMENT"], "embedding-regional")
        self.assertEqual(settings["COSMOS_DB_DATABASE_NAME"], "ChatHistory")
        self.assertEqual(settings["AZURE_SEARCH_INDEX_NAME"], "documents")
        self.assertIn("APPLICATIONINSIGHTS_CONNECTION_STRING", settings)
        self.assertEqual({d["name"] for d in self.resources_of("Microsoft.Insights/diagnosticSettings")},
                         {"chat-app", "chat-search", "chat-openai", "chat-cosmos", "chat-vault", "chat-blobs"})
        schema = json.loads((ROOT / "documents.index.json").read_text(encoding="utf-8"))
        self.assertEqual(schema["name"], settings["AZURE_SEARCH_INDEX_NAME"])
        self.assertEqual({f["name"] for f in schema["fields"]}, {"id", "title", "content", "url"})
        self.assertEqual([f["name"] for f in schema["fields"] if f.get("key")], ["id"])

        containers = self.resources_of("Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers")
        self.assertEqual({c["properties"]["resource"]["id"]: c["properties"]["resource"]["partitionKey"]["paths"]
                          for c in containers}, {settings["COSMOS_DB_SESSIONS_CONTAINER"]: ["/userId"],
                                                 settings["COSMOS_DB_MESSAGES_CONTAINER"]: ["/sessionId"]})
        cosmos = self.one("Microsoft.DocumentDB/databaseAccounts")
        self.assertTrue(cosmos["properties"]["disableLocalAuth"])
        data_role = self.one("Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments")["properties"]
        self.assertEqual(data_role["scope"], cosmos["id"] + "/dbs/ChatHistory")
        self.assertTrue(data_role["roleDefinitionId"].endswith("/00000000-0000-0000-0000-000000000002"))
        self.assertIn(app["id"], data_role["principalId"])

        search = self.one("Microsoft.Search/searchServices")
        self.assertTrue(search["properties"]["disableLocalAuth"])
        roles = self.resources_of("Microsoft.Authorization/roleAssignments")
        reader = next(r for r in roles if r["properties"]["roleDefinitionId"].endswith("1407120a-92aa-4202-b7e9-c0e197c71c8f"))
        self.assertIn(search["id"], reader["id"])
        self.assertIn(app["id"], reader["properties"]["principalId"])
        self.assertTrue(any(r["properties"]["roleDefinitionId"].endswith("5e0bd9bd-7b93-4f28-af87-19fc36ad61bd")
                            and app["id"] in r["properties"]["principalId"] for r in roles))

        for kind in ("Microsoft.CognitiveServices/accounts", "Microsoft.Search/searchServices",
                     "Microsoft.DocumentDB/databaseAccounts", "Microsoft.Storage/storageAccounts",
                     "Microsoft.KeyVault/vaults", "Microsoft.Web/sites"):
            self.assertEqual(self.one(kind)["properties"]["publicNetworkAccess"].lower(), "disabled", kind)
        endpoints = self.resources_of("Microsoft.Network/privateEndpoints")
        self.assertEqual({ep["properties"]["privateLinkServiceConnections"][0]["properties"]["groupIds"][0]
                          for ep in endpoints}, {"account", "searchService", "Sql", "blob", "vault", "sites"})
        zones = self.resources_of("Microsoft.Network/privateDnsZones")
        self.assertEqual(len(zones), 6)
        self.assertEqual(len(self.resources_of("Microsoft.Network/privateEndpoints/privateDnsZoneGroups")), 6)
        self.assertEqual(len(self.resources_of("Microsoft.Network/privateDnsZones/virtualNetworkLinks")), 6)

    def test_grounded_word_export(self):
        compiled = subprocess.run([self.cli, "build", str(self.work / "workload-access.bicep"), "--stdout"],
                                  check=True, capture_output=True, text=True)
        roles = json.loads(compiled.stdout)["resources"]
        roles = roles.values() if isinstance(roles, dict) else roles
        writer, = [role for role in roles if "document-export-writer" in role.get("name", "")]
        self.assertIn("Microsoft.Storage/storageAccounts/blobServices/containers", writer["scope"])
        self.assertIn("parameters('exportContainerName')", writer["scope"])
        audience = "00000000-0000-0000-0000-000000000030"
        self.snapshot({"projectName": "word", "environment": "dev", "deployWorkload": True, "documentExportAudience": audience})
        generated, = [r for r in self.resources_of("Microsoft.Storage/storageAccounts/blobServices/containers") if r["name"].endswith("/generated-documents")]
        self.assertEqual(generated["properties"]["publicAccess"], "None")
        app = self.one("Microsoft.Web/sites")
        settings = {s["name"]: s["value"] for s in app["properties"]["siteConfig"]["appSettings"]}
        self.assertEqual((settings["DOCUMENT_EXPORT_AUDIENCE"], settings["DOCUMENT_EXPORT_CONTAINER"]), (audience, "generated-documents"))
        self.assertIn("DOCUMENT_EXPORT_BLOB_ENDPOINT", settings)
        self.assertEqual(settings["DOCUMENT_EXPORT_MODEL_VERSION"], "2024-11-20")
        writer, = [r for r in self.resources_of("Microsoft.Authorization/roleAssignments") if r["properties"]["roleDefinitionId"].endswith("ba92f5b4-2d11-453d-a403-e96b0029c9fe")]
        self.assertIn(generated["id"], writer["id"])
        self.assertIn(app["id"], writer["properties"]["principalId"])

    def test_public_ingress_and_optional_services(self):
        inputs = {"projectName": "test", "environment": "test", "deployWorkload": True,
                  "enableMonitoring": False, "enableContentSafety": True}
        self.snapshot(inputs)
        config = self.one("Microsoft.Web/sites")["properties"]["siteConfig"]
        self.assertEqual(config["ipSecurityRestrictionsDefaultAction"], "Deny")
        self.assertEqual(config["ipSecurityRestrictions"], [])
        self.assertTrue(config["scmIpSecurityRestrictionsUseMain"])
        self.assertFalse(self.resources_of("Microsoft.Network/privateEndpoints"))
        self.assertFalse(self.resources_of("Microsoft.OperationalInsights/workspaces"))
        self.assertFalse(self.resources_of("Microsoft.Insights/diagnosticSettings"))
        settings = {s["name"]: s["value"] for s in config["appSettings"]}
        self.assertEqual(settings["ENABLE_CONTENT_SAFETY"], "true")
        self.assertNotIn("APPLICATIONINSIGHTS_CONNECTION_STRING", settings)
        accounts = self.resources_of("Microsoft.CognitiveServices/accounts")
        self.assertEqual({r["kind"] for r in accounts}, {"OpenAI", "ContentSafety"})
        self.assertTrue(any(r["properties"]["roleDefinitionId"].endswith("a97b65f3-24c7-4388-baec-2e87135dc908")
                            for r in self.resources_of("Microsoft.Authorization/roleAssignments")))
        self.snapshot(dict(inputs, allowedIpAddresses=["192.0.2.7/32"]))
        config = self.one("Microsoft.Web/sites")["properties"]["siteConfig"]
        self.assertEqual([(r["ipAddress"], r["action"]) for r in config["ipSecurityRestrictions"]],
                         [("192.0.2.7/32", "Allow")])
        self.snapshot(dict(inputs, enablePrivateEndpoints=True))
        self.assertEqual(len(self.resources_of("Microsoft.Network/privateEndpoints")), 7)
        self.assertIn("privatelink.cognitiveservices.azure.com",
                      {z["name"] for z in self.resources_of("Microsoft.Network/privateDnsZones")})


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args, rest = parser.parse_known_args()
    ChatInfrastructure.cli = args.bicep
    unittest.main(argv=[__file__, *rest])
