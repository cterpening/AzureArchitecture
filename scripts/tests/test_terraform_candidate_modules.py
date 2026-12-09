import json
from pathlib import Path
import runpy
import subprocess
import tempfile
import unittest
from unittest.mock import patch


COMPARE = runpy.run_path(str(Path(__file__).resolve().parents[1] / "compare-provider-versions.py"))


class CandidateModuleTests(unittest.TestCase):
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
