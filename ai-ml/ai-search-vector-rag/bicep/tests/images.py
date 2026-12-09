"""Evaluate ordinary and image-enabled infrastructure locally with the Bicep CLI."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
CLI = "bicep"


def snapshot(params):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        for src in ROOT.glob("*.bicep"):
            shutil.copy(src, root / src.name)
        inputs = root / "test.bicepparam"
        inputs.write_text(params, encoding="utf-8")
        subprocess.run([CLI, "snapshot", str(inputs), "--mode", "overwrite", "--location", "eastus2",
                        "--resource-group", "rg-images", "--subscription-id", "00000000-0000-0000-0000-000000000001"],
                       check=True)
        result = json.loads(inputs.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        if result["diagnostics"]:
            raise ValueError(result["diagnostics"])
        return result["predictedResources"]


class Infra(unittest.TestCase):
    def test_default_resources_and_names(self):
        rows = snapshot("using './main.bicep'\nparam projectName = 'imagegallery'\nparam resourceSuffix = 'longtestsuffix'\n")
        self.assertFalse(any(r["type"].endswith("roleAssignments") for r in rows))
        accounts = [r for r in rows if r["type"].endswith("storageAccounts")]
        self.assertEqual(len(accounts), 1)
        self.assertLessEqual(len(accounts[0]["name"]), 24)
        self.assertLessEqual(len(next(r for r in rows if r["type"].endswith("/vaults"))["name"]), 24)

    def test_metadata_search(self):
        rows = snapshot((ROOT / "metadata-example.bicepparam").read_text())
        self.assertEqual(len([r for r in rows if r["type"].endswith("storageAccounts")]), 1)
        self.assertTrue(any(r["name"].endswith("/DocumentMetadata") for r in rows))
        grants = [r for r in rows if r["type"].endswith("roleAssignments")]
        self.assertEqual(len(grants), 2)
        for scope, role in (("/tables/DocumentMetadata", "76199698-9eea-4c19-bc75-cec21354c6b6"),
                            ("/containers/metadata-documents", "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1")):
            self.assertTrue(any(scope in r["id"] and r["properties"]["roleDefinitionId"].endswith(role) for r in grants))

    def test_projection_identity_and_reader(self):
        rows = snapshot((ROOT / "images-example.bicepparam").read_text())
        assets = next(r for r in rows if r["type"].endswith("storageAccounts") and r["name"].startswith("stfig"))
        self.assertFalse(assets["properties"]["allowBlobPublicAccess"])
        images = next(r for r in rows if r["type"].endswith("containers") and r["name"].endswith("image-assets"))
        self.assertEqual(images["properties"]["publicAccess"], "None")
        search = next(r for r in rows if r["type"].endswith("searchServices"))
        self.assertEqual(search["properties"]["authOptions"]["aadOrApiKey"]["aadAuthFailureMode"], "http403")
        grants = [r for r in rows if r["type"].endswith("roleAssignments")]
        self.assertEqual(len(grants), 6)
        inference = [r for r in grants if "rg-example-foundry" in r["id"]]
        self.assertEqual({r["properties"]["roleDefinitionId"].split("/")[-1] for r in inference},
                         {"a97b65f3-24c7-4388-baec-2e87135dc908", "5e0bd9bd-7b93-4f28-af87-19fc36ad61bd"})
        reader = [r for r in grants if r["properties"]["principalId"].endswith("000000000004")]
        self.assertEqual({r["properties"]["roleDefinitionId"].split("/")[-1] for r in reader},
                         {"2a2b9908-6ea1-4ae2-8e65-a410df84e7d1", "1407120a-92aa-4202-b7e9-c0e197c71c8f"})


def main():
    global CLI
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args, rest = parser.parse_known_args()
    CLI = args.bicep
    unittest.main(module=__name__, argv=[__file__, *rest])


if __name__ == "__main__":
    main()
