import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch


spec = importlib.util.spec_from_file_location("avm_ci", Path(__file__).resolve().parents[1] / "avm_ci.py")
ci = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ci)


class TerraformMatrixTest(unittest.TestCase):
    def test_native_hub_change_selects_its_terraform_directory(self):
        hub = "networking/hub-spoke-topology"
        result = ci.matrices({f"{hub}/terraform/tests/topology.tftest.hcl"})
        paths = [path for group in result["terraform"] for path in group["paths"]]
        self.assertEqual(paths, [f"{hub}/terraform", f"{hub}/AVM_Terraform"])

    def test_root_constraint_selects_compatible_tested_cli(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for constraint, expected in ((">= 1.12, < 2.0", "1.13.5"), (">= 1.15, < 2.0", "1.17.3"),
                                         (">= 1.16.0, < 2.0", "1.17.3"), ("~> 1.13.0", "1.13.5")):
                with self.subTest(constraint=constraint):
                    (root / "versions.tf").write_text('terraform {\n  required_version = "' + constraint + '"\n}\n')
                    self.assertEqual(ci.terraform_version(root), expected)
            (root / "versions.tf").write_text('terraform {\n  required_version = "~> 1.16.0"\n}\n')
            with self.assertRaisesRegex(ValueError, "No pinned Terraform CLI"):
                ci.terraform_version(root)

    def test_full_matrix_shards_only_roots_with_the_same_cli(self):
        paths = [f"standard-{i}" for i in range(255)] + [f"recent-{i}" for i in range(258)]
        def version(path):
            return "1.17.3" if path.name.startswith("recent") else "1.13.5"
        with patch.object(ci, "terraform_version", side_effect=version):
            entries = ci.matrix_groups(paths, "terraform")
        self.assertLessEqual(len(entries), 256)
        self.assertCountEqual(paths, [path for entry in entries for path in entry["paths"]])
        for entry in entries:
            for path in entry["paths"]:
                self.assertEqual(entry["terraform_version"], version(Path(path)))

    def test_workload_plan_is_forwarded_only_after_terraform_succeeds(self):
        relative = "sample/AVM_Terraform"
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            tests = root / relative / "tests"
            tests.mkdir(parents=True)
            (tests / "plans.tftest.hcl").touch()
            for success in (True, False):
                consumed = []
                def run(command, **options):
                    self.assertTrue(options["check"])
                    if command[1:] == ["test", "-json", "-verbose"]:
                        options["stdout"].write(b"private test plan\n")
                        if not success:
                            raise subprocess.CalledProcessError(1, command)
                    elif "stdin" in options:
                        consumed.append(options["stdin"].read())
                with (patch.object(ci, "ROOT", root), patch.object(ci.subprocess, "run", side_effect=run),
                      patch.object(ci.runpy, "run_path", return_value={"CHECKED_ROOTS": {relative}})):
                    if success:
                        ci.check("terraform", [relative], "terraform")
                        self.assertEqual(consumed, [b"private test plan\n"])
                    else:
                        with self.assertRaises(subprocess.CalledProcessError):
                            ci.check("terraform", [relative], "terraform")
                        self.assertEqual(consumed, [])


if __name__ == "__main__":
    unittest.main()
