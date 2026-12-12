import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from audit_repository_files import audit


class HelmAuditTest(unittest.TestCase):
    def setUp(self):
        self.temp = TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name).resolve()
        subprocess.run(["git","init","--quiet"],cwd=self.root,check=True)
        self.files = {
            "chart/Chart.yaml": "apiVersion: v2\nname: receipt\nversion: 1.0.0\n",
            "chart/templates/workload.yaml": '{{- $name := required "Set the fixture name" .Values.host }}\napiVersion: v1\nkind: ConfigMap\nmetadata: {name: {{ $name }}}\n',
            "tests/chart-audit-values.yaml": "host: approved\n",
            "other/templates/plain.yaml": "broken: [\n"
        }
        for name, data in self.files.items():
            path = self.root/name
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_text(data,encoding="utf-8")
        subprocess.run(["git","add","--all"],cwd=self.root,check=True,capture_output=True)

    def test_static_checks_leave_chart_unrendered(self):
        report = audit(self.root)
        self.assertEqual([err["file"] for err in report["parse_errors"]], ["other/templates/plain.yaml"])
        self.assertEqual(report["parsed_by_extension"][".yaml"], 2)
        self.assertEqual(report["helm_template_files"],1)
        self.assertEqual(report["helm_charts"][0]["status"],"not_run")
        self.assertIsNone(report["helm_charts"][0]["rendered_manifests"])

    @unittest.skipUnless(os.getenv("HELM_CLI") or shutil.which("helm"),"Helm executable required")
    def test_render_tracks_only_chart_files_and_reports_failure(self):
        helm = os.getenv("HELM_CLI") or shutil.which("helm")
        (self.root/"chart/templates/untracked.yaml").write_text("invalid: [")
        report = audit(self.root, helm)
        self.assertEqual(report["helm_charts"][0]["rendered_manifests"],1)
        self.assertEqual(report["helm_charts"][0]["status"],"rendered")
        (self.root/"tests/chart-audit-values.yaml").write_text("host: ''\n")
        report = audit(self.root, helm)
        self.assertEqual(report["helm_charts"][0]["status"],"failed")
        self.assertIsNone(report["helm_charts"][0]["rendered_manifests"])
        self.assertEqual({err["file"] for err in report["parse_errors"]},{"chart/Chart.yaml","other/templates/plain.yaml"})


if __name__ == "__main__":
    unittest.main()
