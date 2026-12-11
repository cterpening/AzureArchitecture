"""Exercise actual Avro, Spark Structured Streaming, durable checkpoints and Delta merges."""
import json
from pathlib import Path
import tempfile

from pyspark.sql import SparkSession
from capture_to_delta import check_locations, run


def event(item, stock, lsn, order=1, op="u"):
    image = {"item_id": item, "stock": stock}
    return json.dumps({"op": op, "before": image if op == "d" else None, "after": None if op == "d" else image,
                       "source": {"lsn": lsn, "db": "warehouse", "schema": "public", "table": "inventory",
                                  "snapshot": "true" if op == "r" else "false"},
                       "transaction": {"total_order": order}}).encode()


def verify(spark, root):
    capture, target, checkpoint = (str(root / n) for n in ("capture", "current", "checkpoint"))
    def archive(partition, records):
        rows = [(n, str(n), "2026-01-01", data) for n, data in enumerate(records)]
        df = spark.createDataFrame(rows, "SequenceNumber BIGINT, Offset STRING, EnqueuedTimeUtc STRING, Body BINARY")
        df.coalesce(1).write.format("avro").save(f"{capture}/{partition}/2026/01/01")

    def read(checkpoint_path):
        run(spark, capture, target, checkpoint_path, "warehouse", "public", "inventory")
        return [(r.item_id, r.stock, r.source_lsn, r.source_order) for r in
                spark.read.format("delta").load(target).where("NOT deleted").orderBy("item_id").collect()]

    archive(0, [event("A", 10, 100, op="r"), event("B", 20, 100, op="c"), event("A", 10, 100, op="r")])
    assert read(checkpoint) == [("A", 10, 100, 0), ("B", 20, 100, 1)]
    archive(1, [event("A", 15, 101, 2), event("A", 13, 101), event("B", None, 101, op="d"), None])
    assert read(checkpoint) == [("A", 15, 101, 2)]
    archive(2, [event("B", 17, 97), event("A", 1, 90), event("A", 15, 101, 2)])
    assert read(checkpoint) == [("A", 15, 101, 2)]
    assert read(str(root / "new-checkpoint")) == [("A", 15, 101, 2)]
    state = spark.read.format("delta").load(target)
    assert state.where("item_id = 'B' AND deleted AND stock IS NULL AND source_lsn = 101").count() == 1
    assert list((Path(checkpoint) / "commits").glob("[0-9]*"))
    try:
        check_locations([capture, target, target + "/checkpoints"])
        raise AssertionError("overlapping paths accepted")
    except ValueError:
        pass
    archive(3, [event("A", 666, 101, 2)])
    try:
        read(checkpoint)
        raise AssertionError("conflicting history advanced the checkpoint")
    except Exception as exc:
        assert "already committed" in str(exc), exc
    print("Verified capture replay, late changes, ordered updates, duplicates, deletes and conflicting changes.")


if __name__ == "__main__":
    spark = (SparkSession.builder.config("spark.sql.extensions", "io.delta.sql.DeltaSparkSessionExtension")
             .config("spark.sql.catalog.spark_catalog", "org.apache.spark.sql.delta.catalog.DeltaCatalog")
             .config("spark.sql.shuffle.partitions", "2").config("spark.databricks.delta.snapshotPartitions", "2")
             .getOrCreate())
    spark.sparkContext.setLogLevel("WARN")
    try:
        with tempfile.TemporaryDirectory() as scratch:
            verify(spark, Path(scratch))
    finally:
        spark.stop()
