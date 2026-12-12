import importlib.util
from pathlib import Path
import unittest


path = Path(__file__).resolve().parents[1] / "audit-bicep.py"
spec = importlib.util.spec_from_file_location("audit_bicep", path)
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


class ParameterSamples(unittest.TestCase):
    def test_nullable_user_defined_type(self):
        template = {
            "definitions": {"Ingress": {"type": "object"}},
            "parameters": {"targets": {"$ref": "#/definitions/Ingress", "nullable": True}},
        }
        for supplied in ({}, {"targets": {"value": None}}, {"targets": {"value": {"primary": "test.invalid"}}}):
            with self.subTest(supplied=supplied):
                self.assertEqual(audit.validate_sample(template, {"parameters": supplied}), [])
        self.assertEqual(audit.validate_sample(template, {"parameters": {"targets": {"value": "bad"}}}),
                         ["wrong parameter type: targets"])
        del template["parameters"]["targets"]["nullable"]
        self.assertEqual(audit.validate_sample(template, {"parameters": {}}), ["missing required parameter: targets"])
        template["definitions"]["Ingress"] = {"$ref": "#/definitions/Ingress"}
        self.assertIn("invalid local type reference", audit.validate_sample(template, {"parameters": {}})[0])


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

class ModuleWorkloads(unittest.TestCase):
    def test_existing_cosmos_reference_has_no_offer_to_validate(self):
        path = Path("demo/bicep/account.bicep")
        account = {"type": "Microsoft.DocumentDB/databaseAccounts"}
        for symbolic in (True, False):
            def check(*resources):
                declarations = {str(i): r for i, r in enumerate(resources)} if symbolic else list(resources)
                return audit.check_template({"resources": declarations}, "module", path)
            reference = dict(account, existing=True)
            self.assertEqual(check(reference), [])
            self.assertEqual(check(reference, dict(account, properties={"databaseAccountOfferType": "Standard"})), [])
            for bad in ({}, {"databaseAccountOfferType": "Other"}):
                self.assertIn("Cosmos DB account must select its Standard offer",
                              check(reference, dict(account, properties=bad)))


    def test_nested_symbolic_resources_must_deploy_the_expected_workload(self):
        path = Path("networking/private-dns-zones/AVM_Bicep/main.bicep")
        link = {"type": "Microsoft.Network/privateDnsZones/virtualNetworkLinks"}
        nested = {"resources": {"link": link}}
        template = {"resources": [{"type": "Microsoft.Resources/deployments", "properties": {"template": nested}}]}
        self.assertEqual(audit.check_template(template, "starter", path), [])
        link["existing"] = True
        self.assertIn(f"missing workload resource: {link['type']}", audit.check_template(template, "starter", path))


class OutputTemplates(unittest.TestCase):
    def test_only_the_exchange_graph_payload_is_output_only(self):
        path = audit.EXCHANGE_PILOT / "main.bicep"
        self.assertEqual(audit.kind(path), "graph-policy-payload")
        template = {"resources": {}, "outputs": {"policies": {"type": "array", "copy": {"count": 4, "input": {}}}}}
        self.assertEqual(audit.check_template(template, audit.kind(path), path), [])
        for invalid in ({}, {"policies": {"type": "array"}}, {"policies": {"type": "string", "value": "wrong"}}):
            self.assertTrue(audit.check_template({**template, "outputs": invalid}, audit.kind(path), path))
        template["resources"]["unexpected"] = {"type": "Microsoft.Storage/storageAccounts"}
        self.assertTrue(audit.check_template(template, audit.kind(path), path))
        ordinary = Path("example/deploy/bicep/main.bicep")
        self.assertIn("starter contains no resource declarations",
                      audit.check_template({"resources": []}, audit.kind(ordinary), ordinary))


class RegionalClusterTemplates(unittest.TestCase):
    def test_existing_cluster_companions_do_not_select_a_kubernetes_version(self):
        companion = Path("compute/aks-baseline/examples/gitops/bicep/main.bicep")
        resources = [{"type": "Microsoft.KubernetesConfiguration/fluxConfigurations"}]
        self.assertEqual(audit.kind(companion), "example")
        self.assertEqual(audit.check_template({"resources": resources}, "example", companion), [])

    def test_cluster_entry_and_game_module_still_require_the_regional_default(self):
        for entry in (Path("compute/aks-baseline/bicep/main.bicep"),
                      Path("industry/gaming-backend/bicep/modules/game-servers.bicep")):
            with self.subTest(entry=entry):
                errors = audit.check_template({"resources": []}, audit.kind(entry), entry)
                self.assertTrue(any("kubernetesVersion must default" in error for error in errors))
