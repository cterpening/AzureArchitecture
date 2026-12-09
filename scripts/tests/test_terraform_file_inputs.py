import os
from pathlib import Path
import runpy
import tempfile
import unittest
from unittest.mock import patch


AUDIT = runpy.run_path(str(Path(__file__).resolve().parents[1] / "audit-terraform.py"))


class SharedTerraformInputs(unittest.TestCase):
    def test_starter_alias_and_terraform_root_select_the_same_module(self):
        native = Path("web/site/terraform")
        avm = Path("web/site/AVM_Terraform")
        example = Path("web/site/examples/demo/terraform")
        roots = {native, avm, example}
        requested = ["web/site", native.as_posix(), avm.as_posix(), example.as_posix()]
        self.assertEqual(AUDIT["selected_roots"](requested, roots), roots)
        self.assertEqual(AUDIT["starter_name"](native), "web/site")
        self.assertEqual(AUDIT["starter_name"](Path("_template/terraform")), "_template")

    def test_stage_and_fingerprint_only_tracked_sibling_sources(self):
        with tempfile.TemporaryDirectory() as tmp:
            work = Path(tmp)
            repo = work / "repository"
            root = Path("data/job/terraform")
            config = root / "main.tf"
            script = Path("data/shared/worker.py")
            test = root / "tests/job.tftest.hcl"
            query = root.parent / "queries/usage.kql"
            certificate = root.parent / "fixtures/test.pub"
            (repo / root).mkdir(parents=True)
            (repo / script.parent).mkdir()
            (repo / config).write_text(
                'locals { worker = file("${path.module}/../../shared/worker.py") }\n'
                'locals { query = file("${path.module}/../queries/${each.key}.kql") }\n'
                'locals { secret = file("${path.module}/../../shared/untracked") }\n', encoding="utf-8")
            (repo / script).write_text("print(1)", encoding="utf-8")
            (repo / script.parent / "untracked").write_text("private", encoding="utf-8")
            for path, text in ((test, 'variables { key = file("../fixtures/test.pub") }'),
                               (certificate, "test key"), (query, "requests")):
                (repo / path.parent).mkdir(parents=True, exist_ok=True)
                (repo / path).write_text(text, encoding="utf-8")
            tracked = [config, script, test, certificate, query]
            unrelated = root.parent / "queries/directions.txt"
            (repo / unrelated).write_text("operator notes", encoding="utf-8")
            listing = b"\0".join(os.fsencode(p.as_posix()) for p in [*tracked, unrelated]) + b"\0"
            stage = work / "stage"
            find = AUDIT["tracked_roots"]
            fingerprint = AUDIT["input_sha256"]
            with patch.dict(find.__globals__, REPO=repo), patch("subprocess.check_output", return_value=listing):
                inputs = find()[root]
                self.assertEqual(set(inputs), set(tracked))
                original = fingerprint(root, inputs, stage)
                self.assertEqual((stage / root / "../../shared/worker.py").read_text(), "print(1)")
                self.assertEqual((stage / root / "../fixtures/test.pub").read_text(), "test key")
                self.assertEqual((stage / root / "../queries/usage.kql").read_text(), "requests")
                self.assertFalse((stage / unrelated).exists())
                self.assertFalse((stage / script.parent / "untracked").exists())
                (repo / script).write_text("print(2)", encoding="utf-8")
                self.assertNotEqual(original, fingerprint(root, inputs))
