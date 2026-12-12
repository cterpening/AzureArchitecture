from datetime import datetime, timedelta, timezone
from pathlib import Path
import sys
import unittest
from unittest.mock import Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from continuity import primary_state, compare


class RoleTransition(unittest.TestCase):
    def state(
        self, primary, gaps=(("OK", "NO GAP"),), protection="MAXIMUM AVAILABILITY"
    ):
        connection = Mock()
        cursor = Mock()
        query = Mock()
        query.fetchone.return_value = (
            907,
            primary,
            "PRIMARY",
            "READ WRITE",
            protection,
        )
        query.fetchall.return_value = gaps
        cursor.execute.return_value = query

        class Session:
            def __enter__(self):
                return cursor

            def __exit__(self, *args):
                pass

        connection.cursor.return_value = Session()
        return primary_state(connection, ["PRDA", "PRDB"])

    def test_roles_and_protection(self):
        now = datetime.now(timezone.utc)
        baseline = dict(
            sid="PRD",
            url="https://sap.example.test/receipt",
            entity={"sha256": "pilot"},
            database=self.state("PRDA"),
            observed_utc=now.isoformat(),
        )
        verified = {
            **baseline,
            "database": self.state("PRDB"),
            "observed_utc": (now + timedelta(seconds=2)).isoformat(),
        }
        compare(baseline, verified)
        for changed in (
            baseline,
            {**verified, "entity": {"sha256": "other"}},
            {**verified, "database": {**verified["database"], "dbid": 42}},
        ):
            with self.assertRaises(ValueError):
                compare(baseline, changed)
        for opts in (
            {"gaps": []},
            {"gaps": [("CHECK CONFIGURATION", "NO GAP")]},
            {"protection": "MAXIMUM PERFORMANCE"},
        ):
            with self.assertRaises(ValueError):
                self.state("PRDA", **opts)
