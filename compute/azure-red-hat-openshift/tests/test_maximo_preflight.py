"""Exercise the operator's offline preflight entry point using synthetic OpenShift API objects."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "maximo" / "preflight.py"


class PreflightTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.folder = Path(temporary.name)
        self.cluster = {"apiVersion": "config.openshift.io/v1", "kind": "ClusterVersion",
                        "metadata": {"name": "version", "generation": 2}, "status": {"observedGeneration": 2,
                        "desired": {"version": "4.20.1"}, "history": [{"state": "Completed", "version": "4.20.1"}],
                        "conditions": [{"type": "Available", "status": "True"}, {"type": "Progressing", "status": "False"}]}}
        self.claims = {}
        for name, mode in (("single", "ReadWriteOnce"), ("shared", "ReadWriteMany")):
            self.claims[name] = {"apiVersion": "v1", "kind": "PersistentVolumeClaim", "metadata": {"namespace": "storage-check"},
                                 "spec": {"volumeName": "pv-" + name, "storageClassName": name, "accessModes": [mode]},
                                 "status": {"phase": "Bound", "accessModes": [mode]}}

    def command(self):
        for name, obj in {"version": self.cluster, **self.claims}.items():
            (self.folder / name).write_text(json.dumps(obj))
        return subprocess.run([sys.executable, str(SCRIPT), "--version-json", "version", "--expected-openshift", "4.20.1",
                               "--namespace", "storage-check", "--rwo", "single", "single", "--rwx", "shared", "shared"],
                              cwd=self.folder, capture_output=True, text=True)

    def test_bound_and_available(self):
        result = self.command()
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_stale_or_incomplete_rollout(self):
        for key, value in (("observedGeneration", 1), ("history", [{"state": "Partial", "version": "4.20.1"}]),
                           ("desired", {"version": "4.20.2"}), ("conditions", [{"type": "Available", "status": "Unknown"}])):
            with self.subTest(key=key):
                prior = self.cluster["status"][key]
                self.cluster["status"][key] = value
                self.assertNotEqual(self.command().returncode, 0)
                self.cluster["status"][key] = prior

    def test_wrong_or_unbound_storage(self):
        claim = self.claims["shared"]
        for field, key, value in (("metadata", "namespace", "other"), ("metadata", "deletionTimestamp", "2026-12-09T00:00:00Z"),
                                  ("status", "phase", "Pending"), ("status", "accessModes", ["ReadWriteOnce"]), ("status", "accessModes", "ReadWriteMany"),
                                  ("spec", "storageClassName", "other"), ("spec", "volumeName", "")):
            with self.subTest(key=key):
                prior = dict(claim[field])
                claim[field][key] = value
                self.assertNotEqual(self.command().returncode, 0)
                claim[field] = prior

    def test_rejects_arbitrary_kubernetes_objects(self):
        self.cluster["kind"] = "ConfigMap"
        result = self.command()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("one ClusterVersion", result.stderr)


if __name__ == "__main__":
    unittest.main()
