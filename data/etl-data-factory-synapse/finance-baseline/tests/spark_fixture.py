"""Run the shipped notebook with the SQL extract and inspect the persisted tables."""
import json
import os
from pathlib import Path
import sys
import tempfile
from uuid import uuid4

from pyspark.sql import SparkSession

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from finance import build_snapshot


def main():
    spark = (SparkSession.builder.appName("finance-baseline-fixture")
             .config("spark.sql.extensions", "io.delta.sql.DeltaSparkSessionExtension")
             .config("spark.sql.catalog.spark_catalog", "org.apache.spark.sql.delta.catalog.DeltaCatalog")
             .config("spark.sql.shuffle.partitions", 2).config("spark.databricks.delta.snapshotPartitions", 1)
             .config("spark.ui.enabled", False).getOrCreate())
    spark.sparkContext.setLogLevel("ERROR")
    try:
        with tempfile.TemporaryDirectory() as temp:
            raw, curated = f"{temp}/raw", f"{temp}/curated"
            batch = "2026-01-15"
            run_id = str(uuid4())
            schema = "TransactionId LONG, Revision INT, AccountId INT, AmountCents LONG, Memo STRING"
            rows = json.loads(os.environ["FINANCE_FIXTURE"])
            spark.createDataFrame(rows, schema).write.parquet(f"{raw}/finance/landing/{run_id}/batch.parquet")
            metrics = build_snapshot(spark, raw, curated, run_id, batch, len(rows))
            assert metrics == {"raw_count": 5, "silver_count": 3, "gold_count": 2, "total_cents": "920"}
            assert build_snapshot(spark, raw, curated, run_id, batch, len(rows)) == metrics
            bronze = spark.read.format("delta").load(f"{raw}/finance/bronze/{run_id}")
            assert bronze.filter("Memo = 'unmapped'").count() == 2
            silver = spark.read.format("delta").load(f"{curated}/finance/silver/{run_id}")
            assert [(r.TransactionId, r.Revision) for r in silver.orderBy("TransactionId").collect()] == [(1, 2), (2, 1), (3, 1)]
            exported = spark.read.parquet(f"{curated}/finance/export/{run_id}").orderBy("AccountId").collect()
            gold = [[r.AccountId, r.TransactionCount, str(r.TotalCents)] for r in exported]
            assert gold == [[10, 2, "620"], [20, 1, "300"]]
            assert all(str(row.BatchDate) == batch and row.RunId == run_id for row in exported)

            conflict = str(uuid4())
            conflicting = [[9, 1, 5, 100, None], [9, 1, 5, 101, None]]
            spark.createDataFrame(conflicting, schema).write.parquet(f"{raw}/finance/landing/{conflict}/batch.parquet")
            try:
                build_snapshot(spark, raw, curated, conflict, batch, 2)
            except ValueError as error:
                assert "Conflicting" in str(error)
            else:
                raise AssertionError("Conflicting revisions were accepted")
            assert not Path(f"{curated}/finance/gold/{conflict}").exists()

            empty = build_snapshot(spark, raw, curated, str(uuid4()), batch, 0)
            assert empty == {"raw_count": 0, "silver_count": 0, "gold_count": 0, "total_cents": "0"}
            print("FINANCE_RESULT " + json.dumps({"run_id": run_id, "metrics": metrics, "gold": gold}))
    finally:
        spark.stop()


if __name__ == "__main__":
    main()
