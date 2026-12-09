import runpy
import tempfile
import unittest
from pathlib import Path

AUDIT = runpy.run_path(str(Path(__file__).resolve().parents[1] / "audit-terraform.py"))


class MockScopeTests(unittest.TestCase):
    def allows(self, provider, extra=""):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            config = provider + '\nresource "azurerm_subscription" "sample" { alias = "sample" }\n' + extra
            (root / "main.tf").write_text(config, encoding="utf-8")
            (root / "plan.tftest.hcl").write_text(
                'mock_provider "azurerm" {}\nrun "check" {\n  command = plan\n'
                '  assert {\n    condition = azurerm_subscription.sample.alias == "sample"\n'
                '    error_message = "wrong alias"\n  }\n}\n', encoding="utf-8")
            return AUDIT["mock_only"](root)

    def test_resource_alias_and_equality_use_the_mocked_provider(self):
        self.assertTrue(self.allows('provider "azurerm" { features {} }'))

    def test_real_provider_alias_is_still_rejected(self):
        self.assertFalse(self.allows('provider "azurerm" { features {} }\nprovider "azurerm" { alias = "billing" }'))

    def test_remote_state_is_still_rejected(self):
        self.assertFalse(self.allows('provider "azurerm" {}', 'data "terraform_remote_state" "saved" {}'))
