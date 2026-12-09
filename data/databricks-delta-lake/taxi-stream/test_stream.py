"""Run in a Spark session with Delta extensions and, optionally, a disposable Cosmos emulator."""
import base64
from datetime import datetime
import json
import os
from pathlib import Path
import tempfile
import unittest
from uuid import uuid4

from delta.tables import DeltaTable
from pyspark.sql import SparkSession
from pipeline import run, serve


def ride(trip, time, miles=2, zone="A"):
    return {"version": 1, "tripId": trip, "endedAt": "2026-01-15T" + time + "Z", "zoneId": zone, "miles": miles}


def fare(trip, time, tip=250):
    return {"version": 1, "tripId": trip, "paidAt": "2026-01-15T" + time + "Z", "cents": 2000, "tipCents": tip}


class StreamTest(unittest.TestCase):
    def test_restart_watermarks_replay_and_serving(self):
        spark = (SparkSession.builder.appName("taxi-replay").master("local[2]")
                 .config("spark.sql.extensions", "io.delta.sql.DeltaSparkSessionExtension")
                 .config("spark.sql.catalog.spark_catalog", "org.apache.spark.sql.delta.catalog.DeltaCatalog")
                 .config("spark.sql.shuffle.partitions", 2).config("spark.ui.enabled", False).getOrCreate())
        self.addCleanup(spark.stop)
        spark.sparkContext.setLogLevel("ERROR")
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            cfg = {k: str(root / k) for k in ("bronze", "silver", "gold", "landing", "checkpoints", "zones")}
            cfg["mode"] = "files"
            Path(cfg["zones"]).write_text("zoneId,neighborhood\nA,Harbor\nB,Park\n")
            for kind in ("rides", "fares"):
                (root / "landing" / kind).mkdir(parents=True)
            def land(kind, number, rows):
                (root / "landing" / kind / f"{number}.jsonl").write_text("\n".join(json.dumps(row) for row in rows) + "\n")
            land("rides", 1, [ride("paid", "12:00:00"), ride("late-fare", "12:10:00", 4),
                              ride("bad-schema", "12:08:00") | {"version": 99}])
            land("fares", 1, [fare("paid", "12:01:00"), fare("bad-schema", "12:09:00")])
            self.assertEqual([r.tripId for r in run(spark, cfg).collect()], ["paid"])
            land("rides", 2, [ride("paid", "12:00:00"), ride("clock", "13:00:00", 1, "B"),
                              ride("outside-join", "12:30:00")])
            land("fares", 2, [fare("paid", "12:01:00"), fare("late-fare", "12:11:00", 400),
                              fare("clock", "13:01:00", 0), fare("outside-join", "12:52:00")])
            self.assertEqual({r.tripId for r in run(spark, cfg).collect()}, {"paid", "late-fare", "clock"})
            land("rides", 3, [ride("too-late", "09:00:00"), ride("unknown-zone", "13:02:00", zone="Missing")])
            land("fares", 3, [fare("too-late", "09:01:00"), fare("unknown-zone", "13:03:00")])
            trips = run(spark, cfg)
            self.assertEqual({r.tripId for r in trips.collect()}, {"paid", "late-fare", "clock"})
            for kind, count in (("rides", 8), ("fares", 8)):
                self.assertEqual(spark.read.format("delta").load(cfg["bronze"] + "/" + kind).count(), count)
            gold_path = cfg["gold"] + "/neighborhoods"
            def version():
                return DeltaTable.forPath(spark, gold_path).history(1).first().version
            previous = version()
            replay = run(spark, cfg)
            self.assertEqual(replay.count(), 3)
            self.assertEqual(version(), previous)
            rows = {r.neighborhood: r for r in spark.read.format("delta").load(gold_path).collect()}
            self.assertEqual((rows["Harbor"].trips, rows["Harbor"].totalTipCents), (2, 650))
            self.assertAlmostEqual(rows["Harbor"].meanTipDollarsPerMile, 1.125)
            print("Spark", spark.version, "verified three enriched trips, 16 raw events, stable Delta version", previous)
            if os.environ.get("TAXI_COSMOS_EMULATOR"):
                from azure.cosmos import CosmosClient, PartitionKey
                with CosmosClient(os.environ["TAXI_COSMOS_EMULATOR"], base64.b64encode(b"fixture").decode(),
                                  enable_endpoint_discovery=False) as client:
                    db = client.create_database("taxi" + uuid4().hex)
                    try:
                        container = db.create_container(id="trips", partition_key=PartitionKey("/zoneId"))
                        serve(trips, container)
                        serve(replay, container)
                        persisted = list(container.read_all_items())
                        self.assertEqual({r["tripId"] for r in persisted}, {"paid", "late-fare", "clock"})
                        self.assertEqual(len(persisted), 3)
                        print("Cosmos emulator verified replay leaves three documents.")
                    finally:
                        client.delete_database(db.id)


if __name__ == "__main__":
    unittest.main(verbosity=2)
