import contextlib
import io
import json
import os
from pathlib import Path
import runpy
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch


AUDIT = runpy.run_path(str(Path(__file__).resolve().parents[1] / "audit-terraform.py"))


def busy_directory():
    error = OSError("directory not empty")
    error.winerror = 145
    return error


class TerraformAuditCleanupTests(unittest.TestCase):
    def test_provider_free_module_initializes_and_runs_without_a_dependency_lock(self):
        terraform = os.environ.get("TERRAFORM") or shutil.which("terraform")
        if not terraform:
            self.skipTest("A Terraform executable is required for the provider-free integration test.")
        check = AUDIT["check"]
        with tempfile.TemporaryDirectory() as directory:
            repo = Path(directory, "repo")
            scratch = Path(directory, "audit")
            root = Path("binding")
            (repo / root).mkdir(parents=True)
            scratch.mkdir()
            config, suite = root / "main.tf", root / "binding.tftest.hcl"
            (repo / config).write_text('output "endpoint" { value = "site-journal" }\n')
            (repo / suite).write_text(
                'run "binding" {\n  command = plan\n  assert {\n'
                '    condition     = output.endpoint == "site-journal"\n'
                '    error_message = "Incorrect endpoint."\n  }\n}\n'
            )
            with patch.dict(check.__globals__, REPO=repo):
                result = check(root, [config, suite], scratch, terraform, None)
            self.assertEqual([result[k] for k in ("fmt", "init", "validate", "mock")], ["passed"] * 4)
            self.assertEqual(result["providers"], {})
            self.assertEqual(result["mock_runs"]["passed"], 1)

    def test_transient_lock_retries_only_the_owned_directory(self):
        real_remove = shutil.rmtree
        with tempfile.TemporaryDirectory() as parent:
            sibling = Path(parent, "unrelated")
            sibling.write_text("keep")
            attempts = []

            def remove(path, **options):
                attempts.append(path)
                if len(attempts) == 1:
                    raise busy_directory()
                real_remove(path, **options)

            with patch("shutil.rmtree", side_effect=remove), patch("time.sleep") as sleep:
                with AUDIT["audit_directory"](dir=parent) as owned:
                    Path(owned, "test.txt").write_text("disposable")
            self.assertEqual(attempts, [AUDIT["cleanup_path"](owned)] * 2)
            sleep.assert_called_once()
            self.assertFalse(Path(owned).exists())
            self.assertEqual(sibling.read_text(), "keep")

    @unittest.skipUnless(os.name == "nt", "Windows provider path and hard link regression")
    def test_long_provider_hard_link_removed_without_touching_mirror(self):
        with tempfile.TemporaryDirectory() as parent:
            mirror = Path(parent, "mirror-package.exe")
            mirror.write_bytes(b"independent mirror entry")
            with AUDIT["audit_directory"](dir=parent) as owned:
                provider = (Path(owned) / ("nested-starter-" * 8) / ".terraform/providers/registry.terraform.io"
                            / "hashicorp/azurerm/4.58.0/windows_amd64/terraform-provider-azurerm_v4.58.0_x5.exe")
                self.assertGreater(len(str(provider)), 260)
                Path(AUDIT["cleanup_path"](provider.parent)).mkdir(parents=True)
                os.link(mirror, AUDIT["cleanup_path"](provider))
            self.assertFalse(Path(owned).exists())
            self.assertEqual(mirror.read_bytes(), b"independent mirror entry")
            self.assertEqual(mirror.stat().st_nlink, 1)

    @unittest.skipUnless(os.name == "nt", "Git pack files are read-only on Windows")
    def test_downloaded_module_git_pack_is_cleaned_up(self):
        with tempfile.TemporaryDirectory() as parent:
            with AUDIT["audit_directory"](dir=parent) as owned:
                pack = Path(owned, ".terraform/modules/hub/.git/objects/pack/example.idx")
                pack.parent.mkdir(parents=True)
                pack.write_bytes(b"index")
                pack.chmod(stat.S_IREAD)
            self.assertFalse(Path(owned).exists())

    def test_deferred_inner_and_outer_cleanup_preserves_native_reports(self):
        main = AUDIT["main"]
        with tempfile.TemporaryDirectory() as parent:
            repo = Path(parent, "source")
            scratch = Path(parent, "scratch")
            scratch.mkdir()
            fixture = repo / "scripts/fixtures/terraform-test.pub"
            fixture.parent.mkdir(parents=True)
            fixture.write_text("test key")
            roots = {}
            for name in ("good", "bad"):
                root = Path(name)
                (repo / root).mkdir()
                config = root / "main.tf"
                suite = root / "check.tftest.hcl"
                (repo / config).write_text('resource "azurerm_resource_group" "site" {}')
                (repo / suite).write_text('mock_provider "azurerm" {}\nrun "test" {\n  command = plan\n}')
                roots[root] = [config, suite]

            def terraform(command, *, cwd, **kwargs):
                self.assertTrue(cwd.is_relative_to(scratch))
                verb = command[1]
                code, stdout = 0, ""
                if verb == "init":
                    (cwd / ".terraform.lock.hcl").write_text("")
                elif verb == "validate":
                    code = int(cwd.name == "bad")
                    errors = [{"severity": "error", "summary": "Undefined variable", "detail": "missing"}] if code else []
                    stdout = json.dumps({"diagnostics": errors})
                elif verb == "test":
                    stdout = json.dumps({"type": "test_summary", "test_summary": {"status": "pass", "passed": 1}})
                elif verb != "fmt":
                    self.fail(f"Unexpected Terraform operation {verb}")
                return subprocess.CompletedProcess(command, code, stdout=stdout, stderr="")

            report = Path(parent, "audit.json")
            receipts = Path(parent, "receipts")
            stderr = io.StringIO()
            with (patch.dict(main.__globals__, REPO=repo, tracked_roots=lambda: roots),
                  patch.object(sys, "argv", ["audit", "--terraform", sys.executable, "--jobs", "1",
                                             "--output", str(report), "--results-dir", str(receipts)]),
                  patch.object(tempfile, "tempdir", str(scratch)),
                  patch("subprocess.check_output", return_value=b'{"terraform_version":"test","platform":"test"}'),
                  patch("subprocess.run", side_effect=terraform), patch("shutil.rmtree", side_effect=busy_directory()),
                  patch("time.sleep") as sleep, contextlib.redirect_stderr(stderr), contextlib.redirect_stdout(io.StringIO())):
                self.assertEqual(main(), 1)
            rows = {r["root"]: r for r in json.loads(report.read_text())["roots"]}
            self.assertEqual((rows["good"]["validate"], rows["good"]["mock"]), ("passed", "passed"))
            self.assertEqual((rows["bad"]["validate"], rows["bad"]["mock"]), ("failed", "not-run"))
            self.assertEqual(rows["bad"]["diagnostics"][0]["summary"], "Undefined variable")
            for name, row in rows.items():
                self.assertEqual(json.loads((receipts / f"{name}.json").read_text()), row)
                self.assertFalse((repo / name / ".terraform.lock.hcl").exists())
            warnings = stderr.getvalue().splitlines()
            self.assertEqual(len(warnings), 3)  # Two independent checkouts and their common scratch parent.
            self.assertTrue(all("deferred cleanup" in w and str(scratch) in w for w in warnings))
            self.assertLessEqual(sleep.call_count, 12)
