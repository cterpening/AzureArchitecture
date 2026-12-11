import runpy
import tempfile
import unittest
from pathlib import Path

AUDIT = runpy.run_path(str(Path(__file__).resolve().parents[1] / "audit-terraform.py"))


class MockScopeTests(unittest.TestCase):
    def test_kubelet_fixture_only_models_an_azure_generated_identity(self):
        reference = "azurerm_kubernetes_cluster.main.kubelet_identity[0]"
        for binding, block, expected in [
            (reference, "", True),
            ("azurerm_kubernetes_cluster.secondary.kubelet_identity[0]", "", False),
            (reference, "kubelet_identity {}", False),
            (reference, 'dynamic "kubelet_identity" {\n  for_each = []\n  content {}\n}', False),
        ]:
            with self.subTest(binding=binding, block=block), tempfile.TemporaryDirectory() as directory:
                source = f'locals {{ kubelet_identity = {binding} }}\nresource "azurerm_kubernetes_cluster" "main" {{\n{block}\n}}'
                work = Path(directory)
                AUDIT["aks_kubelet_fixture"](work, source, "main", "main", "pull")
                override = work / "audit_kubelet_override.tf"
                self.assertEqual(override.exists(), expected)
                if expected:
                    self.assertIn(f"try({reference}", override.read_text(encoding="utf-8"))

    def allows(self, provider, extra="", module_mocks=""):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            config = provider + '\nresource "azurerm_subscription" "sample" { alias = "sample" }\n' + extra
            (root / "main.tf").write_text(config, encoding="utf-8")
            (root / "plan.tftest.hcl").write_text(
                'mock_provider "azurerm" {}\n' + module_mocks + '\nrun "check" {\n  command = plan\n'
                '  assert {\n    condition = azurerm_subscription.sample.alias == "sample"\n'
                '    error_message = "wrong alias"\n  }\n}\n', encoding="utf-8")
            return AUDIT["mock_only"](root)

    def test_resource_alias_and_equality_use_the_mocked_provider(self):
        self.assertTrue(self.allows('provider "azurerm" { features {} }'))

    def test_real_provider_alias_is_still_rejected(self):
        self.assertFalse(self.allows('provider "azurerm" { features {} }\nprovider "azurerm" { alias = "billing" }'))

    def test_remote_state_is_still_rejected(self):
        self.assertFalse(self.allows('provider "azurerm" {}', 'data "terraform_remote_state" "saved" {}'))

    def test_reviewed_avm_requires_its_exact_pin_and_all_inherited_provider_mocks(self):
        module = ('module "vnet" {\n  source = "Azure/avm-res-network-virtualnetwork/azurerm"\n'
                  '  version = "0.23.0"\n}\n')
        mocks = 'mock_provider "azapi" {}\nmock_provider "random" {}'
        self.assertTrue(self.allows('', module, mocks))
        self.assertFalse(self.allows('', module, 'mock_provider "azapi" {}'))
        self.assertFalse(self.allows('', module, 'mock_provider "random" {}'))
        self.assertFalse(self.allows('', module.replace('"0.23.0"', '"~> 0.23.0"'), mocks))
        self.assertFalse(self.allows('', module.replace('Azure/avm-', 'other/avm-'), mocks))
        self.assertFalse(self.allows('', module.replace('version =', 'providers = { azapi = azapi.other }\n  version ='), mocks))

    def test_module_package_fixtures_do_not_become_starter_tests(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / 'tests').mkdir()
            starter = root / 'tests' / 'topology.tftest.hcl'
            starter.touch()
            upstream = root / '.terraform/modules/hub/tests'
            upstream.mkdir(parents=True)
            (upstream / 'example.tftest.hcl').touch()
            (upstream / 'example.tftest.json').touch()
            self.assertEqual(AUDIT["starter_suites"](root), [starter])
