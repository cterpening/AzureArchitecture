import tempfile
import unittest
from pathlib import Path
from check_mounts import MOUNTS, layout, verify_mount, write_probe

class OracleMounts(unittest.TestCase):
    def test_mount_source_and_options(self):
        endpoints = {spec: f"10.10.1.{n}" for n, spec in enumerate(MOUNTS, 4)}
        expected = layout("or1", endpoints)
        self.assertEqual(len(expected), 4)
        for spec, root in MOUNTS.items():
            path = Path(root) / "OR1"
            source = f"{endpoints[spec]}:/or1-{spec}"
            self.assertEqual(expected[path], source)
            record = dict(target=str(path), source=source, fstype="nfs", options="rw,vers=3,hard,proto=tcp")
            verify_mount(path, source, record)
            for bad in (dict(source="10.10.1.9:/other"), dict(target="/"), dict(options="rw,vers=3,soft,proto=tcp")):
                with self.assertRaises(ValueError):
                    verify_mount(path, source, {**record, **bad})

    def test_reject_missing_volume(self):
        with self.assertRaises(ValueError):
            layout("OR1", {"ora-data1": "10.10.1.4"})

    def test_ephemeral_write(self):
        with tempfile.TemporaryDirectory() as work:
            write_probe(Path(work))
            self.assertEqual(list(Path(work).iterdir()), [])

if __name__ == "__main__":
    unittest.main()
