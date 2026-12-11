"""Run an isolated SQL → Spark/Delta → SQL fixture using the repository's local test images."""
import contextlib
import json
import os
from pathlib import Path
import secrets
import subprocess
import time
import unittest
from uuid import uuid4

import pytds


BASE = Path(__file__).resolve().parents[1]
COMPOSE = BASE.parent / "warehouse/tests/compose.yaml"


class FinanceFlow(unittest.TestCase):
    def test_closed_batch_to_serving(self):
        password = secrets.token_hex(24)
        env = dict(os.environ, WAREHOUSE_TEST_PASSWORD=password)
        compose = ["docker", "compose", "-p", "fin" + uuid4().hex, "-f", str(COMPOSE)]
        self.addCleanup(subprocess.run, compose + ["down", "-v"], env=env, check=True)
        subprocess.run(compose + ["up", "-d", "--wait"], env=env, check=True)
        endpoint = subprocess.check_output(compose + ["port", "warehouse", "1433"], text=True, env=env)
        port = int(endpoint.strip().rsplit(":", 1)[1])
        for attempt in range(30):
            try:
                conn = pytds.connect("127.0.0.1", port=port, user="warehousefixture", password=password,
                                     database="master", autocommit=True, timeout=30, login_timeout=3)
                break
            except pytds.Error:
                if attempt == 29:
                    raise
                time.sleep(1)
        with contextlib.closing(conn):
            cursor = conn.cursor()
            for filename in ["source.sql", "serving.sql"]:
                for statement in (BASE / filename).read_text(encoding="utf-8").split("\nGO"):
                    if statement.strip():
                        cursor.execute(statement)
            day = "2026-01-15"
            cursor.execute("INSERT dbo.FinanceSourceBatch VALUES (%s,5,0)", (day,))
            rows = [(1, 1, 10, 100, "earlier"), (1, 2, 10, 500, "unmapped"), (1, 2, 10, 500, "unmapped"),
                    (2, 1, 10, 120, None), (3, 1, 20, 300, None)]
            for row in rows:
                cursor.execute("INSERT dbo.FinanceExport VALUES (%s,%s,%s,%s,%s,%s)", (day, *row))
            with self.assertRaises(pytds.Error):
                cursor.execute("EXEC dbo.ReadFinanceBatch %s", (day,))
            cursor.execute("UPDATE dbo.FinanceSourceBatch SET IsClosed=1 WHERE BatchDate=%s", (day,))
            cursor.execute("EXEC dbo.ReadFinanceBatch %s", (day,))
            source = json.dumps(cursor.fetchall())

            image = os.environ.get("FINANCE_SPARK_IMAGE", "azarch-finance-spark:local")
            cmd = ["docker", "run", "--rm", "--mount", f"type=bind,source={BASE},target=/finance,readonly",
                   "-e", "FINANCE_FIXTURE", "--entrypoint", "/opt/spark/bin/spark-submit", image,
                   "--master", "local[2]", "--driver-memory", "2g", "--jars",
                   "/tmp/taxi-jars/delta-spark.jar,/tmp/taxi-jars/delta-storage.jar", "/finance/tests/spark_fixture.py"]
            result = subprocess.run(cmd, env=dict(os.environ, FINANCE_FIXTURE=source), capture_output=True,
                                    text=True, encoding="utf-8", errors="replace", timeout=600)
            self.assertEqual(result.returncode, 0, (result.stdout + result.stderr)[-5000:])
            payload = json.loads(next(line.removeprefix("FINANCE_RESULT ") for line in result.stdout.splitlines()
                                      if line.startswith("FINANCE_RESULT ")))
            run = payload["run_id"]
            metrics = payload["metrics"]
            for account, count, cents in payload["gold"]:
                cursor.execute("INSERT dbo.FinanceGoldStage VALUES (%s,%s,%s,%s,%s)", (run, day, account, count, cents))
            publish = "EXEC dbo.PublishFinanceBatch %s,%s,%s,%s,%s,%s"
            args = (run, day, metrics["raw_count"], metrics["silver_count"], metrics["gold_count"], metrics["total_cents"])
            with self.assertRaises(pytds.Error):
                cursor.execute(publish, (*args[:-1], "1"))
            cursor.execute("SELECT COUNT(*) FROM dbo.FinancePublication")
            self.assertEqual(cursor.fetchone()[0], 0)
            cursor.execute(publish, args)
            cursor.execute(publish, args)
            cursor.execute("SELECT AccountId,TransactionCount,TotalCents FROM dbo.FinanceAccountSnapshot ORDER BY AccountId")
            self.assertEqual(cursor.fetchall(), [(10, 2, 620), (20, 1, 300)])
            cursor.execute("UPDATE dbo.FinanceGoldStage SET TotalCents=1 WHERE AccountId=10")
            with self.assertRaises(pytds.Error):
                cursor.execute(publish, (*args[:-1], "301"))
            cursor.execute("SELECT SUM(TotalCents) FROM dbo.FinanceAccountSnapshot")
            self.assertEqual(cursor.fetchone()[0], 920)


if __name__ == "__main__":
    unittest.main()
