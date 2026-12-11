from pathlib import Path
import shutil
import struct
import tempfile
import unittest
from unittest.mock import patch

from named_reference import compare, fixture, reference


class NamedReferenceTest(unittest.TestCase):
    def test_distinct_cad_files_and_independent_retrieval(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source, export, different = (root / name for name in ("source.stl", "export.stl", "new.stl"))
            fixture(source)
            fixture(different)
            self.assertEqual(4, struct.unpack("<I", source.read_bytes()[80:84])[0])
            self.assertEqual(284, source.stat().st_size)
            self.assertNotEqual(source.read_bytes(), different.read_bytes())
            with self.assertRaises(FileExistsError):
                fixture(source)
            shutil.copyfile(source, export)
            identifiers = ("revision:A", "dataset:1", "file:1", "geometry")
            with patch("named_reference.socket.gethostname", return_value="PC-A"):
                original = reference(source, *identifiers, "client-a", "fsc-1")
            with patch("named_reference.socket.gethostname", return_value="PC-B"):
                observed = reference(export, *identifiers, "client-b", "fsc-2")
            compare(original, observed, True)
            self.assertEqual(original["sha256"], observed["sha256"])
            for key, changed in (("client", "CLIENT-A"), ("recording_host", "pc-a"), ("fsc", "fsc-1"), ("named_reference", "thumbnail"),
                                 ("revision_uid", "revision:B"), ("dataset_uid", "other"), ("file_uid", "old")):
                with self.subTest(key=key), self.assertRaises(ValueError):
                    compare(original, dict(observed, **{key: changed}), True)
            with self.assertRaises(ValueError):
                compare(original, reference(different, *identifiers, "client-b", "fsc-2"), True)


if __name__ == "__main__":
    unittest.main()
