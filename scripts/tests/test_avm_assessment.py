from pathlib import Path
import runpy
import tempfile
import unittest


ASSESS = runpy.run_path(str(Path(__file__).resolve().parents[1] / "assess-avm.py"))


class AvmAssessmentTests(unittest.TestCase):
    def test_workload_evidence_is_language_specific_and_excludes_existing_references(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp).resolve()
            bicep = root / "bicep"
            bicep.mkdir()
            (bicep / "main.bicep").write_text(
                "resource old 'Microsoft.Search/searchServices@2024-01-01' existing = {}\n"
                "module child './child.bicep' = {}\n")
            (bicep / "child.bicep").write_text("resource job 'Microsoft.App/jobs@2024-01-01' = {}")
            (bicep / "unused.bicep").write_text("resource zone 'Microsoft.Network/privateDnsZones@2024-01-01' = {}")
            (root / "terraform").mkdir()
            (root / "terraform/main.tf").write_text('resource "azurerm_search_service" "workload" {}')
            (root / "AVM_Terraform").mkdir()
            (root / "AVM_Terraform/main.tf").write_text('resource "azurerm_private_dns_zone" "avm_only" {}')
            tracked = set(root.rglob("*"))
            found = ASSESS["evidence"]
            self.assertEqual(found(root, tracked, "Bicep", {}), {"microsoft.app/jobs"})
            self.assertEqual(found(root, tracked, "Terraform", {"azurerm_search_service": "Microsoft.Search/searchServices",
                                                                "azurerm_private_dns_zone": "Microsoft.Network/privateDnsZones"}),
                             {"microsoft.search/searchservices"})

    def test_supporting_resources_and_pattern_leads_cannot_prove_workload_match(self):
        scope = dict(starter="test/example", scope="resource", workload_arm_types="Microsoft.Fabric/capacities",
                     terraform_pattern="pattern")
        result = ASSESS["classify"](scope, {"microsoft.resources/resourcegroups"}, "Terraform",
                                    {("Terraform", "microsoft.resources/resourcegroups"): [{"name": "rg"}]},
                                    {("Terraform", "pattern"): {"name": "pattern", "kind": "pattern"}})
        self.assertEqual(result[0], "Manual")
        self.assertEqual(result[-1]["Microsoft.Fabric/capacities"]["match"], "declaration-unconfirmed")

    def test_requires_gap_for_each_missing_implementation(self):
        check = ASSESS["compatibility_details"]
        with self.assertRaisesRegex(ValueError, "Record the reviewed AVM gap"):
            check("test/example", "Bicep", False, None)
        with self.assertRaisesRegex(ValueError, "Expected a constraint"):
            check("test/example", "Bicep", True, {"gap": "Resource absent"})
        decision = {"gap": "Module requires 400 RU/s", "reviewed_pins": ["service:1.2.3"]}
        self.assertEqual(check("test/example", "Bicep", False, decision), decision)
        self.assertEqual(check("test/example", "Terraform", True, None), {})

    def test_reports_real_pins_and_terraform_submodule_urls(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp).resolve()
            entry = root / "main.tf"
            entry.write_text('module "gateway" {\n  source = "Azure/avm-test/azurerm//modules/gateway"\n  version = "1.2.3"\n}\n')
            pins = ASSESS["implementation_pins"](entry, {entry})
            self.assertEqual(pins, [{"source": "Azure/avm-test/azurerm//modules/gateway", "version": "1.2.3"}])
            self.assertEqual(ASSESS["pin_url"](**pins[0]),
                             "https://registry.terraform.io/modules/Azure/avm-test/azurerm/1.2.3/submodules/gateway")
            main = root / "main.bicep"
            main.write_text("module child './child.bicep' = {}")
            child = root / "child.bicep"
            child.write_text("module example 'br/public:avm/res/example/service:0.5.0' = {}")
            self.assertEqual(ASSESS["implementation_pins"](main, {main, child}),
                             [{"source": "br/public:avm/res/example/service", "version": "0.5.0"}])

    def test_parent_is_only_partial_even_for_a_single_workload_type(self):
        arm = "Microsoft.Sql/servers/databases"
        scope = dict(starter="test/example", scope="resource", workload_arm_types=arm, bicep_pattern="")
        result = ASSESS["classify"](scope, {arm.lower()}, "Bicep",
                                    {("Bicep", "microsoft.sql/servers"): [{"name": "server"}]}, {})
        self.assertEqual(result[0], "Partial")
        self.assertEqual(result[-1][arm], {"match": "parent", "modules": ["server"]})
