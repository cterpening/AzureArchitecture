import os
from pathlib import Path
import runpy
import tempfile
import unittest
from unittest.mock import patch


AUDIT = runpy.run_path(str(Path(__file__).resolve().parents[1] / "audit-terraform.py"))


class SharedTerraformInputs(unittest.TestCase):
    def test_stage_and_fingerprint_only_tracked_sibling_sources(self):
        with tempfile.TemporaryDirectory() as tmp:
            work = Path(tmp)
            repo = work / "repository"
            root = Path("data/job")
            config = root / "main.tf"
            script = Path("data/shared/worker.py")
            (repo / root).mkdir(parents=True)
            (repo / script.parent).mkdir()
            (repo / config).write_text(
                'locals { worker = file("${path.module}/../shared/worker.py") }\n'
                'locals { secret = file("${path.module}/../shared/untracked") }\n', encoding="utf-8")
            (repo / script).write_text("print(1)", encoding="utf-8")
            (repo / script.parent / "untracked").write_text("private", encoding="utf-8")
            listing = b"\0".join(os.fsencode(p.as_posix()) for p in [config, script]) + b"\0"
            stage = work / "stage"
            find = AUDIT["tracked_roots"]
            fingerprint = AUDIT["input_sha256"]
            with patch.dict(find.__globals__, REPO=repo), patch("subprocess.check_output", return_value=listing):
                inputs = find()[root]
                self.assertEqual(set(inputs), {config, script})
                original = fingerprint(root, inputs, stage)
                self.assertEqual((stage / root / "../shared/worker.py").read_text(), "print(1)")
                self.assertFalse((stage / script.parent / "untracked").exists())
                (repo / script).write_text("print(2)", encoding="utf-8")
                self.assertNotEqual(original, fingerprint(root, inputs))
