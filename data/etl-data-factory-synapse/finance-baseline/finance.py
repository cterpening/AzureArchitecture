# Databricks notebook source
"""Turn one closed finance extract into bronze, silver, gold and a SQL export."""
import json
from datetime import date
from uuid import UUID

from pyspark.sql import Window, functions as F


def build_snapshot(spark, raw, curated, run_id, batch_date, source_rows):
    run_id = str(UUID(run_id))
    batch_date = date.fromisoformat(batch_date).isoformat()
    if source_rows < 0:
        raise ValueError("The source row count must be nonnegative.")

    if source_rows:
        extracted = spark.read.parquet(f"{raw}/finance/landing/{run_id}/batch.parquet")
    else:
        extracted = spark.createDataFrame([], "TransactionId LONG, Revision INT, AccountId INT, AmountCents LONG, Memo STRING")

    # ADF activity retries share one run ID. Delta commits the complete bronze
    # snapshot once and keeps the source columns, including unmapped fields.
    bronze_path = f"{raw}/finance/bronze/{run_id}"
    extracted.write.format("delta").mode("ignore").save(bronze_path)
    bronze = spark.read.format("delta").load(bronze_path)
    raw_count = bronze.count()
    if raw_count != source_rows:
        raise ValueError(f"ADF copied {source_rows} rows but bronze contains {raw_count}.")

    fields = ["TransactionId", "Revision", "AccountId", "AmountCents"]
    ledger = bronze.select(*fields)
    invalid = ledger.filter("TransactionId IS NULL OR TransactionId <= 0 OR Revision IS NULL OR Revision <= 0 "
                            "OR AccountId IS NULL OR AccountId <= 0 OR AmountCents IS NULL")
    if invalid.limit(1).count():
        raise ValueError("Invalid finance key, revision, account or amount in the source batch.")
    distinct = ledger.dropDuplicates(fields)
    conflicts = distinct.groupBy("TransactionId", "Revision").count().filter("count > 1")
    if conflicts.limit(1).count():
        raise ValueError("Conflicting values for the same transaction and revision.")

    latest = Window.partitionBy("TransactionId").orderBy(F.col("Revision").desc())
    silver_path = f"{curated}/finance/silver/{run_id}"
    silver = distinct.withColumn("rank", F.row_number().over(latest)).filter("rank = 1").drop("rank")
    silver.write.format("delta").mode("overwrite").save(silver_path)
    persisted = spark.read.format("delta").load(silver_path)
    silver_count = persisted.count()

    gold_path = f"{curated}/finance/gold/{run_id}"
    gold = persisted.groupBy("AccountId").agg(
        F.count("*").alias("TransactionCount"),
        F.sum(F.col("AmountCents").cast("decimal(38,0)")).alias("TotalCents"),
    ).withColumn("BatchDate", F.lit(batch_date).cast("date")).withColumn("RunId", F.lit(run_id))
    gold.write.format("delta").mode("overwrite").save(gold_path)
    published = spark.read.format("delta").load(gold_path)
    published.write.mode("overwrite").parquet(f"{curated}/finance/export/{run_id}")
    totals = published.agg(F.count("*").alias("groups"), F.sum("TotalCents").alias("cents")).first()
    return {"raw_count": raw_count, "silver_count": silver_count, "gold_count": totals.groups,
            "total_cents": str(totals.cents or 0)}


if "dbutils" in globals():
    for parameter in ("lake_host", "run_id", "batch_date", "source_rows"):
        dbutils.widgets.text(parameter, "")
    host = dbutils.widgets.get("lake_host")
    metrics = build_snapshot(
        spark, f"abfss://raw@{host}", f"abfss://curated@{host}",
        dbutils.widgets.get("run_id"), dbutils.widgets.get("batch_date"),
        int(dbutils.widgets.get("source_rows")),
    )
    dbutils.notebook.exit(json.dumps(metrics))
