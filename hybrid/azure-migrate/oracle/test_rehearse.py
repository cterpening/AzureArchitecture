"""Exercise the lag decisions and the synthetic receipt using an optional loopback Oracle Free instance."""

import concurrent.futures
from unittest.mock import MagicMock
import os

import unittest
from uuid import uuid4

import oracledb
from rehearse import check_observations, observe, receipt, seconds
from zoneinfo import ZoneInfo


def sample(minute):
    prefix = f"2026-01-02T10:{minute:02d}:"
    return dict(
        source="SRC",
        standby="DEST",
        role="PHYSICAL STANDBY",
        mode="MOUNTED",
        observed=prefix + "10+00:00",
        metrics={
            k: dict(seconds=n, datum=prefix + "05+00:00", computed=prefix + "07+00:00")
            for k, n in [("transport lag", 2), ("apply lag", 4)]
        },
    )


class Observations(unittest.TestCase):
    def check(self, first, second):
        return check_observations(
            first,
            second,
            source="SRC",
            standby="DEST",
            max_age=10,
            max_transport=5,
            max_apply=6,
        )

    def test_collects_standby_source_rows(self):
        connection = MagicMock()
        cursor = connection.cursor.return_value.__enter__.return_value
        cursor.execute.return_value.fetchone.return_value = (
            "DEST",
            "PHYSICAL STANDBY",
            "MOUNTED",
        )
        cursor.execute.return_value.fetchall.return_value = [
            (name, "+00 00:00:02", "01/02/2026 10:00:01", "01/02/2026 10:00:02")
            for name in ("apply lag", "transport lag")
        ]
        observed = observe(connection, "SRC", ZoneInfo("UTC"))
        self.assertEqual(observed["metrics"]["apply lag"]["seconds"], 2)
        self.assertEqual(
            observed["metrics"]["transport lag"]["datum"], "2026-01-02T10:00:01+00:00"
        )
        self.assertEqual(cursor.execute.call_args.kwargs, {"source": "SRC"})
        cursor.execute.return_value.fetchone.return_value = (
            "SRC",
            "PRIMARY",
            "READ WRITE",
        )
        with self.assertRaises(ValueError):
            observe(connection, "SRC", ZoneInfo("UTC"))

    def test_advance(self):
        self.assertEqual(self.check(sample(1), sample(2))["apply_seconds"], 4)
        self.assertEqual(seconds("+01 02:03:04.5"), 93784.5)
        for value in ["UNKNOWN", "-00 00:00:01", "+00 12:60:20"]:
            with self.subTest(value=value), self.assertRaises(ValueError):
                seconds(value)

    def test_reject_wrong_stale_or_excessive(self):
        for key, value in [
            ("datum", "2026-01-02T10:01:05+00:00"),
            ("seconds", 12),
            ("computed", "2026-01-02T10:05:00+00:00"),
        ]:
            next_obs = sample(2)
            next_obs["metrics"]["transport lag"][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.check(sample(1), next_obs)
        wrong = sample(2)
        wrong["standby"] = "OTHER"
        with self.assertRaises(ValueError):
            self.check(sample(1), wrong)
        stuck = sample(1)
        stuck["observed"] = "2026-01-02T10:01:12+00:00"
        with self.assertRaises(ValueError):
            self.check(sample(1), stuck)


@unittest.skipUnless(
    os.getenv("ORACLE_PROOF_DSN"),
    "Supply the disposable loopback Oracle Free schema to run SQL acceptance.",
)
class Database(unittest.TestCase):
    def connect(self):
        dsn = os.environ["ORACLE_PROOF_DSN"]
        if not dsn.startswith("127.0.0.1:"):
            raise ValueError(
                "Use a disposable loopback database with the fixture schema."
            )
        return oracledb.connect(
            user=os.environ["ORACLE_PROOF_USER"],
            password=os.environ["ORACLE_PROOF_PASSWORD"],
            dsn=dsn,
        )

    def test_receipt_survives_reconnect_and_competing_retries(self):
        identifier = str(uuid4())

        def put(_):
            with self.connect() as connection:
                return receipt(connection, identifier, [321, -21, 50], True)

        with concurrent.futures.ThreadPoolExecutor(2) as pool:
            first, second = pool.map(put, range(2))
        self.assertEqual(first, second)
        self.assertEqual(first["total_cents"], 350)
        with self.connect() as connection:
            self.assertEqual(receipt(connection, identifier, [321, -21, 50]), first)
            with self.assertRaises(ValueError):
                receipt(connection, identifier, [321, -21, 52], True)
            with self.assertRaises(ValueError):
                receipt(connection, str(uuid4()), [1])
        with self.connect() as connection:
            self.assertEqual(receipt(connection, identifier, [321, -21, 50]), first)


if __name__ == "__main__":
    unittest.main()
