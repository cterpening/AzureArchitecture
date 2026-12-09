from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import validate_pattern


class ValidationTests(unittest.TestCase):
    def test_discovery_includes_unpaired_and_nested_starters(self):
        with tempfile.TemporaryDirectory() as folder:
            repo = Path(folder)
            subprocess.run(["git", "init", "-q", folder], check=True)
            for name in ["custom/a/one/main.tf", "reliability/two/bicep/main.bicep",
                         "web/paired/terraform/main.tf", "web/paired/bicep/main.bicep",
                         "web/paired/AVM_Terraform/main.tf", "web/only/terraform/main.tf",
                         "_template/main.tf", "_archive/old/main.tf"]:
                file = repo / name
                file.parent.mkdir(parents=True)
                file.touch()
            subprocess.run(["git", "add", "."], cwd=repo, check=True)
            self.assertEqual(validate_pattern.starter_dirs(repo),
                             sorted([repo / "custom/a/one", repo / "reliability/two", repo / "web/paired",
                                     repo / "web/paired/AVM_Terraform", repo / "web/only"]))

    def test_failed_validation_preserves_state_lock_and_template_inputs(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "bicep").mkdir()
            module = root / "terraform"
            module.mkdir()
            files = ["terraform/main.tf", "bicep/main.bicep", "bicep/input.json", "terraform/terraform.tfstate",
                     "terraform/.terraform.lock.hcl", "terraform/terraform.tfstate.backup",
                     "terraform/.terraform.tfstate.lock.info"]
            for name in files:
                (root / name).write_text("original")
            calls = []
            def run(command, directory, env):
                calls.append(command)
                self.assertEqual(directory, module if command[0] == "terraform" else root)
                self.assertFalse(Path(env["TF_DATA_DIR"]).is_relative_to(root))
                if "--outfile" in command:
                    dest = Path(command[command.index("--outfile") + 1])
                    self.assertFalse(dest.is_relative_to(root))
                    dest.write_text("compiled")
                return "init" not in command
            with patch.object(validate_pattern, "check", side_effect=run):
                self.assertFalse(validate_pattern.validate(root, False))
            self.assertIn("-lockfile=readonly", calls[1])
            self.assertFalse(any("validate" in command for command in calls))
            self.assertTrue(all((root / name).read_text() == "original" for name in files))
