"""Exercise vendor inventory boundaries and the AIX workload with disposable command fixtures."""
import json
from pathlib import Path
import os
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from aix.verify import reconcile
from target import inspect


class SkytapTests(unittest.TestCase):
    def setUp(self):
        self.disk = {"id": "disk-123", "size": 20480}
        self.vm = {"id": "23", "name": "Pilot-A", "runstate": "running", "hardware": {
            "architecture": "power", "guestOS": "approved-template-os", "cpus": 2, "ram": 2048, "disks": [self.disk]}}
        self.environment = {"id": "11", "region": "pilot-region"}
        self.api = {"/v2/configurations/11.json": self.environment, "/v2/configurations/11/vms/23.json": self.vm}
        self.args = ("11", "23", "Pilot-A", "pilot-region", "approved-template-os", 20480)

    def test_power_identity_capacity(self):
        observed = inspect(self.api.__getitem__, *self.args)
        self.assertEqual(observed["disks"][0]["sizeMiB"], 20480)
        for key, value in [("architecture", "x86"), ("guestOS", "other"), ("disks", []), ("disks", [self.disk, self.disk])]:
            old = self.vm["hardware"][key]
            self.vm["hardware"][key] = value
            with self.assertRaises(ValueError):
                inspect(self.api.__getitem__, *self.args)
            self.vm["hardware"][key] = old
        self.disk["size"] = 20479
        with self.assertRaises(ValueError):
            inspect(self.api.__getitem__, *self.args)
        self.environment["region"] = "incorrect"
        with self.assertRaises(ValueError):
            inspect(self.api.__getitem__, *self.args)

    def test_application_inventory_and_reconciliation(self):
        shell = os.getenv("POSIX_SHELL") or shutil.which("sh")
        self.assertIsNotNone(shell, "A POSIX shell is required for the portable workload test.")
        with TemporaryDirectory() as temp:
            folder = Path(temp)
            output = subprocess.check_output([shell, str(ROOT / "aix/pilot-smoke.sh"), str(ROOT / "aix/sample.csv")], text=True).strip()
            self.assertEqual(output, "items=2 total_minor_units=1225")
            bad = folder / "duplicate.csv"
            bad.write_text("P100,3,75\nP100,2,75\n")
            self.assertNotEqual(subprocess.run([shell, str(ROOT / "aix/pilot-smoke.sh"), str(bad)]).returncode, 0)
            # Stub only AIX data collection. The smoke application and checksums execute on the host.
            shell_root = lambda x: str(x).replace("\\", "/")
            env = dict(os.environ, LAB_ROOT=shell_root(folder), SRC_ROOT=shell_root(ROOT), LC_ALL="C")
            result = subprocess.run([shell, str(ROOT / "tests/guest_fixture.sh")], env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(len(reconcile(folder/"source", folder/"restored")), 4)
            (folder/"restored/application.txt").write_text("wrong total\n")
            with self.assertRaisesRegex(ValueError, "application.txt"):
                reconcile(folder/"source", folder/"restored")


if __name__ == "__main__":
    unittest.main()
