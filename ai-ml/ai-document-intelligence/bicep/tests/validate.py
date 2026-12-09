"""Run default, staged, released and invalid custom model Bicep scenarios."""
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
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        for path in ROOT.glob("*.bicep"):
            shutil.copy(path, root / path.name)
        params = root / "test.bicepparam"
        params.write_text("using './main.bicep'\nparam projectName = 'forms'\n" + extra, encoding="utf-8")
        result = subprocess.run([CLI, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                                 "--resource-group", "rg-forms", "--subscription-id", "00000000-0000-0000-0000-000000000001"],
                                capture_output=True, text=True)
        if result.returncode:
            raise ValueError(result.stderr)
        data = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        if data["diagnostics"]:
            raise ValueError(data["diagnostics"])
        return data["predictedResources"]


class Infrastructure(unittest.TestCase):
    def test_default_and_staged(self):
        base = snapshot()
        accounts = [r for r in base if r["type"] == "Microsoft.CognitiveServices/accounts"]
        self.assertEqual(accounts[0]["identity"]["type"], "UserAssigned")
        rows = snapshot("param customModel = {}")
        types = {r["type"]: r for r in rows}
        self.assertEqual(types["Microsoft.CognitiveServices/accounts"]["identity"]["type"], "SystemAssigned, UserAssigned")
        self.assertNotIn("Microsoft.Web/sites", types)
        containers = {r["name"].split("/")[-1]: r for r in rows if r["type"].endswith("/containers")}
        self.assertEqual(set(containers), {"model-training", "model-releases", "documents", "results"})
        self.assertTrue(all(r["properties"]["publicAccess"] == "None" for r in containers.values()))

    def test_versioned_worker(self):
        rows = snapshot("param customModel = { modelId: 'warehouse-v1' }")
        app = next(r for r in rows if r["type"] == "Microsoft.Web/sites")
        config = app["properties"]["siteConfig"]
        self.assertEqual(config["linuxFxVersion"], "Python|3.12")
        self.assertTrue(config["alwaysOn"])
        self.assertEqual(next(e["value"] for e in config["appSettings"] if e["name"] == "MODEL_ID"), "warehouse-v1")
        self.assertEqual(len([r for r in rows if r["type"].endswith("storageAccounts")]), 2)
        grants = [r for r in rows if r["type"].endswith("roleAssignments")]
        for destination, role in (("model-training", "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1"),
                                  ("model-releases", "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1"),
                                  ("results", "ba92f5b4-2d11-453d-a403-e96b0029c9fe")):
            self.assertTrue(any("/containers/" + destination in r["id"] and r["properties"]["roleDefinitionId"].endswith(role)
                                for r in grants))

    def test_invalid_version(self):
        with self.assertRaisesRegex(ValueError, "versioned model"):
            snapshot("param customModel = { modelId: 'latest' }")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args, rest = parser.parse_known_args()
    CLI = args.bicep
    unittest.main(argv=[__file__, *rest])
