"""Run the shipped warehouse SQL over TDS against an isolated loopback Babelfish database."""
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import secrets
import subprocess
import time
import unittest
from uuid import uuid4

import pytds


WAREHOUSE = Path(__file__).resolve().parents[1]
ACTIVITIES = json.loads((WAREHOUSE / "activities.json").read_text(encoding="utf-8"))


class Warehouse(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.password = secrets.token_hex(24)
        env = dict(os.environ, WAREHOUSE_TEST_PASSWORD=cls.password)
        compose = ["docker", "compose", "-p", f"wh{uuid4().hex}", "-f", str(WAREHOUSE / "tests/compose.yaml")]
        cls.addClassCleanup(subprocess.run, compose + ["down", "-v"], env=env, check=True)
        subprocess.run(compose + ["up", "-d", "--wait"], env=env, check=True)
        endpoint = subprocess.check_output(compose + ["port", "warehouse", "1433"], env=env, text=True)
        cls.port = int(endpoint.strip().split(":")[-1])
        deadline = time.monotonic() + 60
        while True:
            try:
                with cls.connect("master") as conn:
                    conn.cursor().execute("SELECT 1")
                break
            except (pytds.Error, OSError):
                if time.monotonic() >= deadline:
                    raise
                time.sleep(1)

    @classmethod
    def connect(cls, database):
        return pytds.connect("127.0.0.1", port=cls.port, database=database, autocommit=True,
                             user="warehousefixture", password=cls.password, timeout=30, login_timeout=4)

    def setUp(self):
        self.database = "wh" + uuid4().hex
        with self.connect("master") as conn:
            conn.cursor().execute(f"CREATE DATABASE {self.database}")
        self.addCleanup(self.drop_database)
        self.connection = self.connect(self.database)
        self.addCleanup(self.connection.close)
        self.cursor = self.connection.cursor()
        for batch in (WAREHOUSE / "schema.sql").read_text(encoding="utf-8").split("\nGO"):
            if batch.strip():
                self.cursor.execute(batch)

    def drop_database(self):
        with self.connect("master") as conn:
            conn.cursor().execute(f"DROP DATABASE {self.database}")

    def stage(self, batch, rows, expected=None):
        for row in rows:
            self.cursor.execute("INSERT INTO dbo.WhSaleStage VALUES (%s,%s,%s,%s,%s)", (batch, *row))
        self.cursor.execute("INSERT INTO dbo.WhBatch VALUES (%s,%s)", (batch, len(rows) if expected is None else expected))

    def run_batch(self, number):
        with self.connect(self.database) as conn:
            proc = ACTIVITIES[0]["typeProperties"]["storedProcedureName"]
            conn.cursor().execute(f"EXEC {proc} @BatchId=%s", (number,))

    def totals(self):
        self.cursor.execute(ACTIVITIES[1]["typeProperties"]["scripts"][0]["text"])
        return self.cursor.fetchone()

    def test_incremental_sale_correction_dimension_rename_and_replay(self):
        self.stage(1, [(10, 7, "North", 250), (10, 7, "North", 250), (11, 7, "North", 300)])
        self.run_batch(1)
        self.assertEqual(self.totals(), (2, 550))
        self.stage(2, [(10, 7, "North revised", 400), (12, 8, "East", 100)])
        self.run_batch(2)
        self.run_batch(1)
        self.run_batch(2)
        self.cursor.execute("SELECT CustomerName, SaleCount, TotalCents FROM dbo.WhSalesByCustomer ORDER BY CustomerId")
        self.assertEqual(self.cursor.fetchall(), [("North revised", 2, 700), ("East", 1, 100)])
        self.assertEqual(self.totals(), (3, 800))

    def test_gaps_conflicts_and_incomplete_publish_preserve_checkpoint(self):
        with self.assertRaises(pytds.Error):
            self.run_batch(2)
        self.stage(1, [(10, 7, "North", 250)], expected=2)
        with self.assertRaises(pytds.Error):
            self.run_batch(1)
        self.cursor.execute("INSERT INTO dbo.WhSaleStage VALUES (1,10,7,'North',300)")
        with self.assertRaises(pytds.Error):
            self.run_batch(1)
        self.cursor.execute("UPDATE dbo.WhSaleStage SET AmountCents=250")
        self.run_batch(1)
        self.stage(2, [(11, 7, "North", 100), (12, 7, "West", 150)])
        with self.assertRaises(pytds.Error):
            self.run_batch(2)
        self.cursor.execute("SELECT LastBatch FROM dbo.WhCursor")
        self.assertEqual(self.cursor.fetchone(), (1,))
        self.assertEqual(self.totals(), (1, 250))

    def test_concurrent_duplicate_delivery(self):
        self.stage(1, [(10, 7, "North", 250)])
        with ThreadPoolExecutor(max_workers=2) as pool:
            list(pool.map(self.run_batch, [1, 1]))
        self.assertEqual(self.totals(), (1, 250))

    def test_dimension_conflicts_preserve_display_spelling_and_checkpoint(self):
        self.stage(1, [(10, 7, "North", 125)])
        self.run_batch(1)
        self.stage(2, [(11, 7, "North", 100), (12, 7, "NORTH", 200)])
        for conflicting_name in ("NORTH", "North "):
            with self.subTest(name=conflicting_name):
                self.cursor.execute("UPDATE dbo.WhSaleStage SET CustomerName=%s WHERE SaleId=12", (conflicting_name,))
                with self.assertRaises(pytds.Error):
                    self.run_batch(2)
                self.cursor.execute("SELECT LastBatch FROM dbo.WhCursor")
                self.assertEqual(self.cursor.fetchone(), (1,))
                self.assertEqual(self.totals(), (1, 125))
        self.cursor.execute("UPDATE dbo.WhSaleStage SET CustomerName='North' WHERE SaleId=12")
        self.run_batch(2)
        self.assertEqual(self.totals(), (3, 425))


if __name__ == "__main__":
    unittest.main(verbosity=2)
