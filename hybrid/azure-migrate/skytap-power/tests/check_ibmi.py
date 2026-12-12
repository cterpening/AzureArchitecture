"""Exercise the production controller with recorded IBM services shapes and an actual SQL batch."""
from contextlib import ExitStack
from pathlib import Path
import re
import sqlite3
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from ibmi import native


class Pilot:
    def __init__(self):
        self.system = "SOURCE"
        self.lib_exists = False
        self.owner = "PILOTOWNER"
        self.reader = "PILOTREAD"
        self.visible = True
        self.events = []
        self.source = sqlite3.connect(":memory:")
        self.restored = sqlite3.connect(":memory:")
        self.source.executescript((ROOT / "ibmi/sample.sql").read_text().replace("PILOTSRC.", ""))

    def rows(self, _, query, *args):
        db = self.source if self.system == "SOURCE" else self.restored
        if query.startswith("VALUES"):
            return [[self.system]]
        if "OBJECT_STATISTICS('QSYS'" in query:
            return [[args[0]]] if self.lib_exists else []
        if "QSYS2.OBJECT_STATISTICS" in query:
            return [[i, "*FILE", self.owner] for i in ("PILOTDATA", "RUNRESULT")]
        if "QSYS2.OBJECT_PRIVILEGES" in query:
            rows = []
            for file in ("PILOTDATA", "RUNRESULT"):
                for grantee in sorted(["*PUBLIC", self.owner, self.reader] if self.visible else [self.reader]):
                    rows.append([file, "*FILE", grantee, "*ALL" if grantee == self.owner else "*USE", *["YES"]*10, None])
            return rows
        return db.execute(re.sub(r"PILOT[A-Z]+\.", "", query), args).fetchall()

    def command(self, _, text):
        self.events.append(text)
        if text.startswith("RSTLIB"):
            self.source.backup(self.restored)
            self.lib_exists = True
        if text.startswith("SBMJOB"):
            match = re.fullmatch(r"SBMJOB CMD\(RUNSQL SQL\('(.*)'\) COMMIT\(\*NONE\) NAMING\(\*SQL\)\) JOB\(PILOTCHECK\) JOBQ\(QGPL/QBATCH\)", text)
            assert match, text
            self.restored.execute(match.group(1).replace("''", "'").replace("PILOTDST.", ""))
            self.restored.commit()


class IBMiTests(unittest.TestCase):
    def setUp(self):
        self.pilot = Pilot()
        self.addCleanup(self.pilot.source.close)
        self.addCleanup(self.pilot.restored.close)
        self.enterContext(patch.object(native, "rows", self.pilot.rows))
        self.enterContext(patch.object(native, "command", self.pilot.command))
        self.evidence = native.save(None, "SOURCE", "PILOTSRC", "PILOTXFER", "WAVE1")
        self.assertIn("PVTAUT(*YES)", self.pilot.events[-1])
        self.pilot.system = "TARGET"

    def restore(self, target="PILOTDST"):
        return native.restore(None, "TARGET", self.evidence, target, "PILOTXFER", "WAVE1", timeout=1)

    def test_restored_authorities_and_submitted_job(self):
        result = self.restore()
        self.assertEqual((result["objects"], result["authorityRows"], result["items"], result["totalMinorUnits"]), (2, 6, 2, 1225))
        self.assertIn("OPTION(*NEW) ALWOBJDIF(*COMPATIBLE) PVTAUT(*YES)", self.pilot.events[-2])
        self.assertEqual(self.pilot.restored.execute("SELECT RUNID FROM RUNRESULT").fetchone()[0], result["jobMarker"])

    def test_authority_drift_blocks_job(self):
        self.pilot.reader = "DIFFERENT"
        with self.assertRaisesRegex(ValueError, "authorities"):
            self.restore()
        self.assertFalse(any(e.startswith("SBMJOB") for e in self.pilot.events))

    def test_visibility_and_object_owner(self):
        self.pilot.visible = False
        with self.assertRaisesRegex(ValueError, "visibility"):
            self.restore()

    def test_refuses_wrong_existing_or_source_library(self):
        for target in ["QSYS", "PILOTSRC", "PILOTXFER", "PILOT;DROP"]:
            with self.assertRaises(ValueError):
                self.restore(target)
        self.pilot.lib_exists = True
        with self.assertRaisesRegex(ValueError, "fresh"):
            self.restore()
        self.pilot.lib_exists = False
        self.pilot.system = "SOURCE"
        with self.assertRaisesRegex(ValueError, "database name"):
            self.restore()
        self.assertFalse(any(e.startswith("RSTLIB") for e in self.pilot.events))


if __name__ == "__main__":
    unittest.main()
