"""Exercise the actual replay and promotion procedures over TDS with two distinct SQL users."""
from concurrent.futures import ThreadPoolExecutor
import contextlib
import os
from pathlib import Path
import secrets
import subprocess
import time
import unittest
from uuid import uuid4

import pytds


BASE = Path(__file__).resolve().parents[1]
COMPOSE = BASE.parents[1] / "etl-data-factory-synapse/warehouse/tests/compose.yaml"


class Replay(unittest.TestCase):
    def setUp(self):
        password = secrets.token_hex(24)
        env = dict(os.environ, WAREHOUSE_TEST_PASSWORD=password)
        compose = ["docker", "compose", "-p", "replay" + uuid4().hex, "-f", str(COMPOSE)]
        self.addCleanup(subprocess.run, compose + ["down", "-v"], env=env, check=True)
        subprocess.run(compose + ["up", "-d", "--wait"], env=env, check=True)
        host = subprocess.check_output(compose + ["port", "warehouse", "1433"], text=True, env=env)
        self.port = int(host.strip().rsplit(":", 1)[1])
        self.password = password
        for attempt in range(30):
            try:
                self.admin = self.login("warehousefixture")
                break
            except pytds.Error:
                if attempt == 29:
                    raise
                time.sleep(1)
        self.addCleanup(self.admin.close)
        self.sql = self.admin.cursor()
        for statement in (BASE / "recovery.sql").read_text().split("\nGO"):
            if statement.strip():
                self.sql.execute(statement)
        # The password is a fresh hex-only test value generated above. No Azure credentials are used.
        for user in ("primaryfactory", "recoveryfactory"):
            self.sql.execute(f"CREATE LOGIN {user} WITH PASSWORD='{password}'")
            self.sql.execute(f"CREATE USER {user} FOR LOGIN {user}")
            self.sql.execute(f"GRANT EXECUTE ON dbo.ReplayFinanceRange TO {user}")
        self.sql.execute("INSERT dbo.FinanceReplayControl (FeedId,ActiveFactory,StandbyFactory) VALUES (1,'primaryfactory','recoveryfactory')")

    def login(self, name):
        return pytds.connect("127.0.0.1", port=self.port, user=name, password=self.password,
                             database="master", autocommit=True, timeout=20, login_timeout=4)

    def replay(self, user, run, size):
        with contextlib.closing(self.login(user)) as db:
            cur = db.cursor()
            cur.execute("EXEC dbo.ReplayFinanceRange %s,%s", (str(run), size))
            return cur.fetchone()

    def test_regional_replay(self):
        self.sql.execute("INSERT dbo.FinanceReplaySource VALUES (1,'A',100),(2,'B',-50),(3,'C',30),(4,'D',20),(6,'F',60)")
        first = uuid4()
        receipt = self.replay("primaryfactory", first, 2)
        self.assertEqual(receipt, ("primaryfactory", 1, 0, 2, 2, 2, "B"))
        self.assertEqual(self.replay("primaryfactory", first, 2), receipt)
        with self.assertRaises(pytds.Error):
            self.replay("recoveryfactory", uuid4(), 1)
        switch = "EXEC dbo.SwitchFinanceFactory 'primaryfactory','recoveryfactory',1,%s,%s"
        with self.assertRaises(pytds.Error):
            self.sql.execute(switch, (1, 1))
        with contextlib.closing(self.login("recoveryfactory")) as db, self.assertRaises(pytds.Error):
            db.cursor().execute(switch, (2, 2))
        self.sql.execute(switch, (2, 2))
        with self.assertRaises(pytds.Error):
            self.replay("primaryfactory", uuid4(), 1)
        with self.assertRaises(pytds.Error):
            self.replay("recoveryfactory", uuid4(), 10)
        self.sql.execute("SELECT LastEventId,PublishedRows FROM dbo.FinanceReplayControl")
        self.assertEqual(self.sql.fetchone(), (2, 2))
        self.sql.execute("SELECT COUNT(*) FROM dbo.FinanceReplayResult")
        self.assertEqual(self.sql.fetchone()[0], 2)
        self.sql.execute("INSERT dbo.FinanceReplaySource VALUES (5,'E',-12)")
        # Simultaneous permitted runs must consume different contiguous ranges.
        with ThreadPoolExecutor(2) as workers:
            results = list(workers.map(lambda run: self.replay("recoveryfactory", run, 2), [uuid4(), uuid4()]))
        self.assertEqual(sorted(results, key=lambda row: row[2]), [
            ("recoveryfactory", 2, 2, 4, 2, 4, "D"), ("recoveryfactory", 2, 4, 6, 2, 6, "F")])
        self.assertEqual(self.replay("recoveryfactory", uuid4(), 2), ("recoveryfactory", 2, 6, 6, 0, 6, "F"))
        self.sql.execute("SELECT COUNT(*), COUNT(DISTINCT EventId), SUM(AmountCents) FROM dbo.FinanceReplayResult")
        self.assertEqual(self.sql.fetchone(), (6, 6, 148))
        self.sql.execute("SELECT COUNT(*) FROM dbo.FinanceReplayReceipt")
        self.assertEqual(self.sql.fetchone()[0], 4)


if __name__ == "__main__":
    unittest.main()
