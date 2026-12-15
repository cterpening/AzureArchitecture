import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import avm_ci
import caf_check as caf


TAGS = "\n".join(f'    "{key}" = "example"' for key in caf.TAGS)
IDENTITY = 'resource "azurerm_user_assigned_identity" "app" {}'
DIAGNOSTIC = 'resource "azurerm_monitor_diagnostic_setting" "app" {}'


class CafTests(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.root = Path(scratch.name)

    def put(self, name, text=""):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def git(self, *args):
        return subprocess.check_output(
            ["git", "-c", "user.name=CAF test", "-c", "user.email=caf@example.invalid",
             "-c", "commit.gpgsign=false", *args], cwd=self.root).decode().strip()

    def commit(self):
        self.git("add", "-A")
        self.git("commit", "-qm", "fixture")
        return self.git("rev-parse", "HEAD")

    def test_caf_terraform_pin_supports_all_validated_roots(self):
        workflow = caf.ROOT / ".github/workflows/caf-compliance.yml"
        pin, = re.findall(r'^\s*terraform_version:\s*"([\d.]+)"\s*$',
                          workflow.read_text(encoding="utf-8"), re.M)
        self.assertIn(pin, avm_ci.TERRAFORM_PINS)
        roots = caf.starter_roots(caf.ROOT)
        self.assertTrue(roots)
        with patch.object(avm_ci, "TERRAFORM_PINS", (pin,)):
            for path in sorted(roots):
                with self.subTest(root=path):
                    self.assertEqual(avm_ci.terraform_version(caf.ROOT / path), pin)

    def test_nested_starters_and_real_source_gaps(self):
        starter = "custom/group/one"
        for prefix in ("_archive/old", "_template/starter", "scripts/tests/fixture", f"{starter}/.terraform/cache",
                       f"{starter}/modules/child"):
            self.put(f"{prefix}/main.tf", IDENTITY + "\n" + DIAGNOSTIC)
        file = self.put(f"{starter}/main.tf")
        self.put(f"{starter}/tags.tf", "locals {\n  tags = {\n" + TAGS + "\n  }\n}\n")
        self.assertEqual(caf.starter_roots(self.root), {Path(starter)})
        report = self.root / "scan.md"
        file.write_text("/*\n" + IDENTITY + "\n*/\n# " + DIAGNOSTIC)
        self.assertFalse(caf.scan(self.root, report, True))
        self.assertIn(f"| `{starter}` | Declared | Missing | Missing |", report.read_text(encoding="utf-8"))
        self.assertTrue(caf.scan(self.root, report, False))
        file.write_text(IDENTITY + "\n" + DIAGNOSTIC)
        self.assertTrue(caf.scan(self.root, report, True))
        tags = self.root / starter / "tags.tf"
        tags.write_text(tags.read_text().replace('"Owner"', '"OtherOwner"'))
        self.assertFalse(caf.scan(self.root, report, True))
        self.assertIn("Missing Owner", report.read_text(encoding="utf-8"))

    def test_empty_scan_fails(self):
        self.assertFalse(caf.scan(self.root, self.root / "scan.md", True))

    def test_reviewed_extensions_restore_checks_when_a_workload_is_added(self):
        for root in caf.EXTENSION_COMPANIONS:
            self.put(root / "main.tf", (caf.ROOT / root / "main.tf").read_text(encoding="utf-8"))
            self.assertNotIn(root, caf.caf_roots(self.root))
            for addition in ('resource "azurerm_virtual_machine" "app" {}', 'module "unexpected" {}',
                             'resource "azapi_resource" "app" { type = "Microsoft.Compute/virtualMachines@2024-03-01" }',
                             'resource "azapi_resource" "app" { type = var.kind }'):
                with self.subTest(root=root, addition=addition):
                    self.put(root / "more.tf", addition)
                    self.assertIn(root, caf.caf_roots(self.root))
            (self.root / root / "more.tf").unlink()

    def test_radius_recipes_only_skip_caf_when_they_are_pure_bindings(self):
        for name in caf.RADIUS_BINDINGS:
            source = (caf.ROOT / name / "main.tf").read_text(encoding="utf-8")
            self.put(name / "main.tf", source)
            self.assertNotIn(name, caf.caf_roots(self.root))
            self.assertIn(name, caf.starter_roots(self.root))
            for block in ('resource "azurerm_key_vault" "new" {}', 'module "child" {}',
                          'data "example" "lookup" {}', 'provider "example" {}'):
                with self.subTest(name=name, block=block):
                    self.put(name / "more.tf", block)
                    self.assertIn(name, caf.caf_roots(self.root))
            (self.root / name / "more.tf").unlink()
            self.put(name / "more.tf.json", '{"module": {}}')
            self.assertIn(name, caf.caf_roots(self.root))
        unknown = Path("other/recipes/example")
        self.put(unknown / "main.tf", source)
        self.assertIn(unknown, caf.caf_roots(self.root))

    def test_directory_policy_reopens_caf_for_arm_and_child_modules(self):
        name = caf.DIRECTORY_PILOT
        self.put(name / "main.tf", (caf.ROOT / name / "main.tf").read_text(encoding="utf-8"))
        self.assertIn(name, caf.starter_roots(self.root))
        self.assertNotIn(name, caf.caf_roots(self.root))
        for block in ('resource "azurerm_storage_account" "new" {}', 'module "child" {}',
                      'provider "azurerm" {}', 'data "azurerm_client_config" "current" {}'):
            with self.subTest(block=block):
                self.put(name / "extra.tf", block)
                self.assertIn(name, caf.caf_roots(self.root))
        (self.root / name / "extra.tf").unlink()
        self.put(name / "extra.tf.json", '{}')
        self.assertIn(name, caf.caf_roots(self.root))

    def test_identity_exception_is_limited_to_reviewed_network_resources(self):
        name = "networking/network-security-module"
        resources = "\n".join(f'resource "{kind}" "example" {{}}'
                              for kind in sorted(caf.IDENTITY_EXCEPTIONS[name]["resources"]))
        source = "locals {\n  tags = {\n" + TAGS + "\n  }\n}\n" + resources
        file = self.put(f"{name}/terraform/main.tf", source)
        report = self.root / "scan.md"
        self.assertTrue(caf.scan(self.root, report, True))
        self.assertIn(f"| `{name}` | Declared | Reviewed exception | Declared |",
                      report.read_text(encoding="utf-8"))
        for addition in ('resource "azurerm_linux_web_app" "added" {}', 'module "child" { source = "./child" }'):
            with self.subTest(addition=addition):
                file.write_text(source + "\n" + addition)
                self.assertFalse(caf.scan(self.root, report, True))
        file.write_text(source)
        self.put("other/network/main.tf", source)
        self.assertFalse(caf.scan(self.root, report, True))

    def test_atlas_private_endpoint_exceptions_follow_the_reviewed_types(self):
        name = "compute/azure-container-apps-jobs/atlas-private-link"
        diagnostic = json.loads(caf.EXCEPTIONS.read_text())[name]
        identity = caf.IDENTITY_EXCEPTIONS[name]
        actual = (caf.ROOT / name / "terraform" / "main.tf").read_text(encoding="utf-8")
        file = self.put(f"{name}/terraform/main.tf", actual)
        self.assertEqual(caf.starter_checks(file.parent, diagnostic, identity)[1:],
                         ("Reviewed exception", "Reviewed exception"))
        file.write_text(actual + '\nresource "azurerm_key_vault" "added" {}\n')
        self.assertEqual(caf.starter_checks(file.parent, diagnostic, identity)[1:], ("Missing", "Missing"))

    def test_reviewed_exception_requires_current_workload(self):
        name = "storage/netapp-cross-region/enterprise-share"
        source = 'resource "azurerm_netapp_volume" "primary" {}\n' + DIAGNOSTIC
        file = self.put(f"{name}/terraform/main.tf", source)
        entry = caf.IDENTITY_EXCEPTIONS[name]
        self.assertEqual(caf.starter_checks(file.parent, None, entry)[1], "Reviewed exception")
        self.assertEqual(caf.starter_checks(file.parent, None)[1], "Missing")
        for addition in ('resource "azurerm_netapp_account" "new" {}', 'module "workload" { source = "./app" }'):
            file.write_text(source + "\n" + addition)
            self.assertEqual(caf.starter_checks(file.parent, None, entry)[1], "Missing")

    def test_diagnostic_exception_requires_current_workload(self):
        name = "devops/azure-dashboard"
        file = self.put(f"{name}/main.tf", 'resource "azurerm_portal_dashboard" "main" {}\n' + IDENTITY)
        exceptions = json.loads(caf.EXCEPTIONS.read_text())
        self.assertEqual(caf.starter_checks(file.parent, exceptions[name])[2], "Reviewed exception")
        self.assertEqual(caf.starter_checks(file.parent, None)[2], "Missing")
        file.write_text(file.read_text() + '\nresource "azurerm_key_vault" "new" {}\n')
        self.assertEqual(caf.starter_checks(file.parent, exceptions[name])[2], "Missing")

    def test_avm_diagnostic_exceptions_follow_the_reviewed_calls(self):
        exceptions = json.loads(caf.EXCEPTIONS.read_text())
        for starter, label in [("storage/managed-disks-zrs", "disk"), ("networking/private-dns-zones", "zone")]:
            with self.subTest(starter=starter):
                name = starter + "/AVM_Terraform"
                exception = exceptions[name]
                for source in (caf.ROOT / name).glob("*.tf"):
                    self.put(Path(name) / source.name, source.read_text(encoding="utf-8-sig"))
                root = self.root / name
                pin = exception["modules"][label]
                module_file, = (source for source in root.glob("*.tf") if f'module "{label}"' in source.read_text())
                original = module_file.read_text()
                self.assertEqual(caf.starter_checks(root, exception)[2], "Reviewed exception")
                for changed in [
                    original.replace(pin["source"], "./different-module"),
                    original.replace(f'"{pin["version"]}"', f'"~> {pin["version"]}"'),
                    original.replace(f'module "{label}"', f'module "{label}_renamed"'),
                    original + '\nmodule "other" { source = "./other" }',
                    original + '\nmodule other { source = "./other" }',
                    original + '\nresource "azurerm_key_vault" "added" {}',
                    original.replace(pin["source"], "./different-module") + f'\n# source = "{pin["source"]}"',
                ]:
                    module_file.write_text(changed, encoding="utf-8")
                    self.assertEqual(caf.starter_checks(root, exception)[2], "Missing")
                module_file.write_text(original, encoding="utf-8")
                self.put(Path(name) / "extra.tf.json", '{"module": {"unreviewed": {"source": "./other"}}}')
                self.assertEqual(caf.starter_checks(root, exception)[2], "Missing")

    def test_nested_or_quoted_module_metadata_cannot_satisfy_a_pin(self):
        expected = {"disk": {"source": "Azure/avm-res-compute-disk/azurerm", "version": "0.5.0"}}
        source = '''
module "disk" {
  source = "./unreviewed"
  version = "1.0.0"
  tags = {
    source = "Azure/avm-res-compute-disk/azurerm"
    version = "0.5.0"
  }
}
'''
        modules, found_identity = caf.module_declarations(source)
        self.assertNotIn(modules, (expected, {}))
        self.assertFalse(found_identity)

    def test_module_identity_requires_reviewed_source_pin_and_own_input(self):
        content = '''
module "vault" {
  source = "Azure/avm-res-recoveryservices-vault/azurerm"
  version = "1.4.0"
  managed_identities = { system_assigned = true }
}
'''
        self.assertTrue(caf.module_declarations(content)[1])
        for changed in (
            content.replace("true", "false"), content.replace("1.4.0", "~> 1.4"),
            content.replace("Azure/avm-res-", "Example/avm-res-"),
            content.replace("  managed_identities", "  tags = {\n    managed_identities").replace("true }", "true }\n  }"),
        ):
            self.assertFalse(caf.module_declarations(changed)[1])

    def test_network_security_identity_exception_follows_module_pin(self):
        name = "networking/network-security-module/AVM_Terraform"
        entry = caf.IDENTITY_EXCEPTIONS[name]
        root = self.root / name
        for source in (caf.ROOT / name).glob("*.tf"):
            self.put(Path(name) / source.name, source.read_text(encoding="utf-8-sig"))
        self.assertEqual(caf.starter_checks(root, None, entry)[1], "Reviewed exception")
        file = root / "main.tf"
        original = file.read_text()
        for altered in [original.replace('version = "0.7.0"', 'version = "0.7.1"'),
                        original.replace('module "nsg_tier"', 'module "unreviewed"'),
                        original + '\nmodule "other" { source = "./unknown" }']:
            file.write_text(altered)
            self.assertEqual(caf.starter_checks(root, None, entry)[1], "Missing")

    def test_heredoc_does_not_supply_module_metadata(self):
        call = ('module "vault" {\n'
                '  source = "Azure/avm-res-recoveryservices-vault/azurerm"\n'
                '  version = "1.4.0"\n'
                '  managed_identities = { system_assigned = true }\n}\n')
        heredoc = 'locals {\n  sample = <<-TEMPLATE\n' + call + '  TEMPLATE\n}\n'
        self.assertEqual(caf.module_declarations(heredoc), ({}, False))
        self.assertTrue(caf.module_declarations(heredoc + call)[1])
        self.assertFalse(caf.module_declarations(heredoc + call.replace("true", "false"))[1])

    def test_avm_identity_inputs_match_each_reviewed_schema(self):
        def identity(source, version, setting):
            content = f'module "workload" {{\n  source = "{source}"\n  version = "{version}"\n  {setting}\n}}'
            return caf.module_declarations(content)[1]

        batch = "Azure/avm-res-batch-batchaccount/azurerm"
        policy = "Azure/avm-ptn-policyassignment/azurerm"
        cluster = "Azure/avm-res-containerservice-managedcluster/azurerm"
        setting = 'identity = { type = "SystemAssigned" }'
        array_setting = 'identity = [{ type = "SystemAssigned" }]'
        combined = "managed_identities = { system_assigned = true, user_assigned_resource_ids = [] }"
        self.assertTrue(identity(batch, "0.3.0", array_setting))
        self.assertFalse(identity(batch, "0.3.0", setting))
        self.assertTrue(identity(policy, "0.2.2", setting))
        self.assertFalse(identity(policy, "0.2.2", array_setting))
        self.assertTrue(identity(cluster, "0.9.0", combined))
        self.assertFalse(identity(cluster, "0.9.0", combined.replace("true", "false")))

    def test_private_windows_workload_declares_bastion_diagnostics(self):
        name = "networking/nat-gateway-secure-egress"
        self.assertNotIn(name, json.loads(caf.EXCEPTIONS.read_text()))
        for source in (caf.ROOT / name / "terraform").glob("*.tf"):
            self.put(Path(name) / source.name, source.read_text(encoding="utf-8-sig"))
        starter = self.root / name
        self.assertEqual(caf.starter_checks(starter, None)[2], "Declared")
        config = starter / "monitoring.tf"
        audit_block = r'(?ms)^resource "azurerm_monitor_diagnostic_setting" "windows_bastion" \{.*?^\}'
        source, count = re.subn(audit_block, "", config.read_text())
        self.assertEqual(count, 1)
        config.write_text(source)
        self.assertEqual(caf.starter_checks(starter, None)[2], "Missing")

    def test_known_diagnostic_categories(self):
        # These resource types have no diagnostic-settings metric exports.
        # Update together with the cited references in diagnostic-setting-scopes.md.
        no_metrics = {
            "azurerm_cosmosdb_account", "azurerm_dashboard_grafana", "azurerm_data_protection_backup_vault",
            "azurerm_recovery_services_vault", "azurerm_static_web_app", "azurerm_synapse_workspace",
            "azurerm_nat_gateway", "azurerm_private_dns_resolver", "azurerm_route_server", "azurerm_virtual_hub",
        }
        settings = re.compile(r'(?ms)^resource "azurerm_monitor_diagnostic_setting" "[^"]+" \{(.*?)^}')
        for root in caf.starter_roots(caf.ROOT):
            for file in (caf.ROOT / root).glob("*.tf"):
                text = file.read_text(encoding="utf-8-sig")
                for body in settings.findall(text):
                    target = re.search(r'(?m)^\s*target_resource_id\s*=\s*(.+)$', body)
                    if target is None:
                        continue
                    expression = target[1].strip()
                    if expression.split(".")[0] in no_metrics:
                        self.assertNotRegex(body, r'\bcategory\s*=\s*"AllMetrics"', str(file))
                    if re.fullmatch(r'azurerm_storage_account\.\w+\.id', expression):
                        self.assertNotRegex(body, r'\b(?:enabled_log|log)\s*\{', str(file))
                    self.assertNotRegex(body, r'\bretention_policy\s*\{', str(file))

    def test_new_arm_target_expires_metadata_only_exception(self):
        name = "hybrid/arc-kubernetes"
        file = self.put(f"{name}/main.tf", 'resource "azurerm_resource_group_template_deployment" "arm" {\n'
                                            '  template_content = jsonencode({\n    resources = []\n  })\n}')
        entry = json.loads(caf.EXCEPTIONS.read_text())[name]
        self.assertEqual(caf.starter_checks(file.parent, entry)[2], "Reviewed exception")
        file.write_text(file.read_text().replace("[]", "var.workloads"))
        self.assertEqual(caf.starter_checks(file.parent, entry)[2], "Missing")

    def test_azapi_requires_typed_diagnostic_resource(self):
        arm_type = 'type = "Microsoft.Insights/diagnosticSettings@2020-01-01-preview"'
        for block, expected in [
                ("resource \"azapi_resource\" \"diag\" {\n  body = { properties = {} }\n  " + arm_type + "\n}", True),
                ("resource \"azapi_resource\" \"other\" { body = { " + arm_type + " } }", False),
                ('locals {\n  ' + arm_type + "\n}", False),
                ('resource "azapi_resource" "other" {\n  ' + arm_type.replace("Settings@", "SettingsOther@") + "\n}", False),
                ('# resource "azapi_resource" "other" {\n# ' + arm_type + "\n# }", False)]:
            with self.subTest(block=block):
                file = self.put("governance/groups/main.tf", block)
                self.assertEqual(caf.starter_checks(file.parent, None)[2], "Declared" if expected else "Missing")

    def test_changed_roots_from_git(self):
        self.git("init", "-q")
        first = Path("custom/team/starter's [$name]")
        second = Path("networking/second")
        gone = self.put("old/removed/main.tf")
        for folder in (first, second):
            self.put(folder / "main.tf")
        base = self.commit()
        self.put("README.md", "docs")
        docs = self.commit()
        self.assertEqual(caf.changed_roots(self.root, base, docs), [])
        self.put(first / "modules/subnet/settings.tf")
        self.put(first / "variables.tf")
        single = self.commit()
        self.assertEqual(caf.changed_roots(self.root, base, single), [first])
        gone.unlink()
        self.put(second / "network.tf")
        both = self.commit()
        self.assertEqual(caf.changed_roots(self.root, base, both), sorted([first, second]))
        with self.assertRaises(subprocess.CalledProcessError):
            caf.changed_roots(self.root, "missing-ref", both)

    def test_init_and_validate_failures_propagate(self):
        roots = [Path("custom/team/one"), Path("web/two"), Path("web/three")]
        calls = []

        def terraform(args, cwd):
            action = (cwd.relative_to(self.root), args[1])
            calls.append(action)
            return subprocess.CompletedProcess(args, int(action in [(roots[0], "init"), (roots[1], "validate")]))

        with patch.object(caf, "changed_roots", return_value=roots), patch.object(caf.subprocess, "run", terraform):
            self.assertFalse(caf.validate_changed(self.root, "base", "head"))
        self.assertEqual(calls, [(roots[0], "init"), (roots[1], "init"), (roots[1], "validate"),
                                 (roots[2], "init"), (roots[2], "validate")])
        with patch.object(caf, "changed_roots", return_value=[]), patch.object(caf.subprocess, "run") as run:
            self.assertTrue(caf.validate_changed(self.root, "base", "head"))
            run.assert_not_called()


if __name__ == "__main__":
    unittest.main()
