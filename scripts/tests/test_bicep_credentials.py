import importlib.util
from pathlib import Path
import unittest


path = Path(__file__).resolve().parents[1] / "audit-bicep.py"
spec = importlib.util.spec_from_file_location("audit_bicep", path)
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


class CredentialSamples(unittest.TestCase):
    def test_sample_requires_a_usable_vault_reference(self):
        template = {"parameters": {"secret": {"type": "secureString"}}}
        vault = {"id": "/subscriptions/example/resourceGroups/rg/providers/Microsoft.KeyVault/vaults/kv"}
        for parameter, valid in [
            ({"reference": {"keyVault": vault, "secretName": "example"}}, True),
            ({"value": "example-placeholder"}, False),
            ({"reference": {"keyVault": vault}}, False),
            ({"reference": {"keyVault": {"id": "kv"}, "secretName": "example"}}, False),
        ]:
            with self.subTest(parameter=parameter):
                self.assertEqual(audit.validate_sample(template, {"parameters": {"secret": parameter}}) == [], valid)

    def test_secure_defaults_and_storage_log_scopes(self):
        path = Path("test/example/bicep/main.bicep")
        template = {"parameters": {"secret": {"type": "securestring", "defaultValue": "[[literal"}},
                    "resources": [{"type": "Microsoft.Insights/diagnosticSettings",
                                   "scope": "[resourceId('Microsoft.Storage/storageAccounts', 'storage')]",
                                   "properties": {"logs": [{"category": "StorageWrite", "enabled": True}]}}]}
        errors = audit.check_template(template, "module", path)
        self.assertTrue(any("literal default" in error for error in errors))
        self.assertTrue(any("storage data-plane logs" in error for error in errors))
        template["parameters"]["secret"].pop("defaultValue")
        template["resources"][0]["scope"] = "[resourceId('Microsoft.Storage/storageAccounts/blobServices', 'storage', 'default')]"
        self.assertEqual(audit.check_template(template, "module", path), [])
