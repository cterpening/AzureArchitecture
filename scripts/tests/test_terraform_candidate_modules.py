import json
import os
from pathlib import Path
import shutil
import runpy
import subprocess
import tempfile
import unittest
from unittest.mock import patch


COMPARE = runpy.run_path(str(Path(__file__).resolve().parents[1] / "compare-provider-versions.py"))


class CandidateModuleTests(unittest.TestCase):
    def test_output_only_recipe_runs_its_plan_without_installing_providers(self):
        terraform = os.environ.get("TERRAFORM") or shutil.which("terraform")
        if not terraform:
            self.skipTest("Terraform is required for this integration test.")
        with tempfile.TemporaryDirectory() as folder:
            repo = Path(folder) / "repo"
            scratch = Path(folder) / "scratch"
            root = Path("binding")
            (repo / root).mkdir(parents=True)
            scratch.mkdir()
            config, suite = root / "main.tf", root / "binding.tftest.hcl"
            (repo / config).write_text('output "endpoint" { value = "journal" }\n')
            (repo / suite).write_text(
                'run "binding" {\n  command = plan\n  assert {\n'
                '    condition = output.endpoint == "journal"\n'
                '    error_message = "Incorrect endpoint."\n  }\n}\n'
            )
            providers = COMPARE["required_providers"](repo / root, COMPARE["CANDIDATES"])
            self.assertEqual(providers, {})
            with patch.object(COMPARE["audit"], "REPO", repo):
                row = COMPARE["check"](terraform, root, [config, suite], None,
                                       COMPARE["override"](providers), scratch, None)
            self.assertEqual((row["providers"], row["validate"], row["mock"]), ({}, "passed", "passed"))
            self.assertEqual(row["runs"]["passed"], 1)

    def test_module_root_installs_dependencies_in_its_own_checkout(self):
        with tempfile.TemporaryDirectory() as folder:
            repo = Path(folder) / "repo"
            root = Path("networking/variant")
            (repo / root).mkdir(parents=True)
            (repo / root / "main.tf").write_text('module "vnet" { source = "./unreviewed" }')
            suite = root / "example.tftest.hcl"
            (repo / suite).write_text('run "check" {\n  command = plan\n}\n')
            scratch = Path(folder) / "scratch"
            scratch.mkdir()
            calls = []

            def terraform(cli, args, work, data):
                calls.append(args[0])
                self.assertEqual(data, work / ".terraform")
                self.assertTrue(work.is_relative_to(scratch))
                if args[0] == "init":
                    self.assertIn("-backend=false", args)
                    self.assertIn(f"-plugin-dir={repo}", args)
                    (work / ".terraform.lock.hcl").write_text("")
                else:
                    self.assertEqual(args[0], "validate")
                    self.assertTrue((work / ".terraform.lock.hcl").exists())
                return subprocess.CompletedProcess(args, 0, json.dumps({"diagnostics": []}), "")

            check = COMPARE["check"]
            with (patch.object(COMPARE["audit"], "REPO", repo),
                  patch.dict(check.__globals__, run=terraform)):
                row = check("terraform", root, [root / "main.tf", suite], None, "terraform {}", scratch, repo)
            self.assertEqual(calls, ["init", "validate"])
            self.assertEqual(row["validate"], "passed")
            self.assertEqual(row["mock"], "manual-review")
