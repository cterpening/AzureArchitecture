"""Check that ephemeral inputs receive Terraform validation without persisting their values."""
from importlib import util
import os
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch


class EphemeralInputTests(unittest.TestCase):
    def test_ephemeral_input_remains_subject_to_validation(self):
        cli = os.environ.get("TERRAFORM_CLI") or shutil.which("terraform")
        if not cli or not util.find_spec("hcl2"):
            self.skipTest("Set TERRAFORM_CLI and install python-hcl2 to run the Terraform input check.")
        script = Path(__file__).resolve().parents[1] / "audit-terraform-examples.py"
        spec = util.spec_from_file_location("audit_terraform_examples", script)
        audit = util.module_from_spec(spec)
        spec.loader.exec_module(audit)
        with tempfile.TemporaryDirectory() as folder, patch.object(audit, "REPO", Path(folder)):
            root = Path(folder)
            (root / "variables.tf").write_text('''variable "password" {
  type = string
  sensitive = true
  ephemeral = true
  validation {
    condition = length(var.password) >= 8
    error_message = "Supply at least eight characters."
  }
}
''', encoding="utf-8")
            sample = root / "terraform.tfvars.example"
            sample.write_text("# Supply TF_VAR_password at runtime.\n", encoding="utf-8")
            self.assertEqual(audit.check(sample, cli)["status"], "passed")
            with patch.object(audit, "fixture", return_value="short"):
                result = audit.check(sample, cli)
            self.assertEqual(result["status"], "failed")
            self.assertIn("Invalid value for variable", [error["summary"] for error in result["diagnostics"]])
