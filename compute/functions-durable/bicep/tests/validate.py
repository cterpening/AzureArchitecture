"""Compile and evaluate the baseline, classification profile and invalid input locally."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
CLI = "bicep"


def run(*args):
    return subprocess.run([CLI, *map(str, args)], capture_output=True, text=True)


def snapshot(parameters):
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        for src in ROOT.glob("*.bicep"):
            shutil.copyfile(src, base / src.name)
        params = base / "test.bicepparam"
        params.write_text(parameters, encoding="utf-8")
        result = run("snapshot", params, "--mode", "overwrite", "--location", "eastus2",
                     "--resource-group", "test-rg", "--subscription-id", "00000000-0000-0000-0000-000000000001")
        if result.returncode:
            return [], [result.stderr]
        doc = json.loads((base / "test.snapshot.json").read_text(encoding="utf-8-sig"))
        return doc["predictedResources"], doc["diagnostics"]


class ClassificationTests(unittest.TestCase):
    def test_baseline(self):
        resources, errors = snapshot("using './main.bicep'\n")
        self.assertFalse(errors, errors)
        types = {r["type"] for r in resources}
        self.assertNotIn("Microsoft.DocumentDB/databaseAccounts", types)
        self.assertNotIn("Microsoft.CognitiveServices/accounts", types)
        self.assertNotIn("Microsoft.ServiceBus/namespaces", types)
        app = next(r for r in resources if r["type"] == "Microsoft.Web/sites")
        self.assertNotIn("CLASSIFIER_ID", {s["name"] for s in app["properties"]["siteConfig"]["appSettings"]})

    def test_classification(self):
        example = ROOT / "classification-example.bicepparam"
        compiled = run("build-params", example, "--stdout")
        self.assertEqual(compiled.returncode, 0, compiled.stderr)
        resources, errors = snapshot(example.read_text(encoding="utf-8"))
        self.assertFalse(errors, errors)
        by_type = {r["type"]: r for r in resources}
        app = by_type["Microsoft.Web/sites"]
        self.assertEqual(app["identity"]["type"], "SystemAssigned")
        settings = {s["name"]: s["value"] for s in app["properties"]["siteConfig"]["appSettings"]}
        self.assertEqual(settings["CLASSIFIER_ID"], "intake-v1")
        self.assertEqual(settings["ClassifyBus__fullyQualifiedNamespace"], "docs-docdemo123-dev.servicebus.windows.net")
        self.assertEqual(settings["CLASSIFIER_ENDPOINT"], "https://docs-docdemo123-dev.cognitiveservices.azure.com/")
        self.assertEqual(settings["MANIFEST_ENDPOINT"], "https://docs-docdemo123-dev.documents.azure.com:443/")
        self.assertIn("primaryEndpoints.blob", settings["DOCUMENT_BLOB_ENDPOINT"])
        incoming = by_type["Microsoft.Storage/storageAccounts/blobServices/containers"]
        queue = by_type["Microsoft.ServiceBus/namespaces/queues"]
        cog = by_type["Microsoft.CognitiveServices/accounts"]
        self.assertEqual(incoming["properties"]["publicAccess"], "None")
        self.assertEqual(cog["kind"], "FormRecognizer")
        for t in ("Microsoft.ServiceBus/namespaces", "Microsoft.CognitiveServices/accounts", "Microsoft.DocumentDB/databaseAccounts"):
            self.assertTrue(by_type[t]["properties"]["disableLocalAuth"])
        roles = {r["properties"]["roleDefinitionId"].split("/")[-1]: r for r in resources
                 if r["type"] == "Microsoft.Authorization/roleAssignments"}
        for role, scope in [("2a2b9908-6ea1-4ae2-8e65-a410df84e7d1", incoming),
                            ("4f6d3b9b-027b-4f4c-9142-0e5a2a2247e0", queue),
                            ("a97b65f3-24c7-4388-baec-2e87135dc908", cog)]:
            self.assertIn(scope["id"], roles[role]["id"])
            self.assertIn(app["id"], roles[role]["properties"]["principalId"])
        cosmos_role = by_type["Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments"]["properties"]
        self.assertTrue(cosmos_role["scope"].endswith("/dbs/documents/colls/manifests"))
        self.assertIn(app["id"], cosmos_role["principalId"])
        partition = by_type["Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers"]["properties"]["resource"]["partitionKey"]
        self.assertEqual(partition["paths"], ["/id"])

    def test_invalid_classifier_id(self):
        _, errors = snapshot("using './main.bicep'\nparam documentClassifierId = 'outer/name'\n")
        self.assertIn("Invalid trained classifier ID", str(errors))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    CLI = parser.parse_args().bicep
    unittest.main(argv=[__file__])
