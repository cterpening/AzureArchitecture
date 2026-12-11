import unittest
import uuid
from build_restore_rehearsal import render, unc

class SqlRehearsal(unittest.TestCase):
    def setUp(self):
        self.run_id = uuid.UUID("12345678-1234-5678-1234-567812345678")
        self.paths = [r"\\sqlanf.example.org\ledger-data\dbfiles", r"\\sqlanf.example.org\ledger-log\dbfiles",
                      r"\\backup.example.org\recovery\sql's backup"]

    def test_restore_moves_and_marker(self):
        sql = render(*self.paths, self.run_id)
        self.assertIn("sql''s backup", sql)
        self.assertIn("RESTORE VERIFYONLY", sql)
        self.assertIn("AnfRestore_" + self.run_id.hex + ".ldf'", sql)
        self.assertIn("WHERE id='" + str(self.run_id) + "'", sql)
        self.assertNotIn("WITH REPLACE", sql)
        self.assertNotIn("DROP DATABASE", sql)
        self.assertNotIn("NO_CHECKSUM", sql)
        for folder, ext in zip(self.paths[:2], [".mdf", ".ldf"]):
            self.assertIn(folder + "\\AnfRestore_" + self.run_id.hex + ext, sql)

    def test_invalid_roots(self):
        for path in (r"Z:\folder", r"\\host\share", r"\\host\share\..\other", r"\\host\share\dir$(abc)"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                unc(path)
        with self.assertRaises(ValueError):
            render(self.paths[0], self.paths[0].upper(), self.paths[2], self.run_id)

if __name__ == "__main__":
    unittest.main()
