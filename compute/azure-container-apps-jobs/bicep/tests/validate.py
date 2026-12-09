"""Check the mirror deployment gate and evaluate the real Bicep job module."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
CLI = "bicep"


def compile_file(*args):
    result = subprocess.run([CLI, *map(str, args)], text=True, capture_output=True, check=True)
    return result.stdout


class MirrorInfrastructureTests(unittest.TestCase):
    def test_base_entry(self):
        template = json.loads(compile_file("build", ROOT / "main.bicep", "--stdout"))
        self.assertTrue(template["parameters"]["atlasMirror"].get("nullable") or
                        template["parameters"]["atlasMirror"].get("defaultValue", "missing") is None)
        resources = template["resources"]
        if isinstance(resources, dict):
            resources = resources.values()
        nested, = [r for r in resources if r["type"].lower() == "microsoft.resources/deployments"]
        self.assertIn("parameters('atlasMirror')", nested["condition"])
        self.assertIn("parameters('atlasMirror')", nested["properties"]["parameters"]["settings"]["value"])
        original, = [r for r in resources if r["type"] == "Microsoft.App/jobs"]
        self.assertEqual(original["properties"]["configuration"]["triggerType"], "Manual")

    def snapshot(self, cron=None):
        image = "example.azurecr.io/mirror@sha256:" + "a" * 64
        identity = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example/providers/Microsoft.ManagedIdentity/userAssignedIdentities/mirror"
        values = dict(image=image, identityId=identity, identityClientId="00000000-0000-0000-0000-000000000002",
                      atlasSecretUri="https://example.vault.azure.net/secrets/atlas-uri", sourceDatabase="sales",
                      sourceCollection="invoices", workspaceId="00000000-0000-0000-0000-000000000003",
                      mirrorId="00000000-0000-0000-0000-000000000004", tableName="Invoices")
        if cron:
            values["cron"] = cron
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)
            shutil.copy(ROOT / "atlas-mirror.bicep", path)
            (path / "settings.json").write_text(json.dumps(values))
            params = path / "case.bicepparam"
            params.write_text("using './atlas-mirror.bicep'\nparam settings = loadJsonContent('./settings.json')\n"
                              "param location = 'eastus2'\nparam environment = 'test'\nparam environmentId = '/env'\nparam tags = {}\n")
            compile_file("snapshot", params, "--mode", "overwrite", "--resource-group", "example",
                         "--subscription-id", "00000000-0000-0000-0000-000000000001", "--location", "eastus2")
            snapshot = json.loads((path / "case.snapshot.json").read_text())
        self.assertFalse(snapshot["diagnostics"])
        job, = snapshot["predictedResources"]
        config = job["properties"]["configuration"]
        self.assertEqual((config["triggerType"], config["scheduleTriggerConfig"]["cronExpression"]), ("Schedule", cron or "*/5 * * * *"))
        self.assertEqual(config["secrets"], [{"name": "atlas-uri", "keyVaultUrl": values["atlasSecretUri"], "identity": identity}])
        self.assertEqual(config["registries"], [{"server": "example.azurecr.io", "identity": identity}])
        self.assertIn(identity, job["identity"]["userAssignedIdentities"])
        container, = job["properties"]["template"]["containers"]
        self.assertEqual(container["image"], image)
        env = {v["name"]: v for v in container["env"]}
        self.assertEqual(env["ATLAS_URI"], {"name": "ATLAS_URI", "secretRef": "atlas-uri"})
        self.assertEqual(env["FABRIC_TABLE"]["value"], values["tableName"])

    def test_default_schedule(self):
        self.snapshot()

    def test_custom_schedule(self):
        self.snapshot("15 * * * *")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("--bicep", default="bicep")
    args, rest = parser.parse_known_args()
    CLI = args.bicep
    unittest.main(argv=[__file__, *rest])
