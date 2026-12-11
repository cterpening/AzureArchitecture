"""Databricks Spark job to publish channel sales from two complete source-system snapshots."""
import argparse
import json
import re
from pyspark.sql import SparkSession, Window, functions as F

SCHEMA = "order_id string,revision long,business_day date,channel string,net_cents long,status string"
KEYS = ["business_day", "channel"]
PUBLIC = KEYS + ["order_count", "net_cents"]


def publish(spark, shop, web, output, sequence):
    from delta.tables import DeltaTable
    if sequence < 1:
        raise ValueError("Supply a positive snapshot sequence.")
    def source(path, expected):
        frame = spark.read.option("header", True).option("mode", "FAILFAST").schema(SCHEMA).csv(path)
        wrong = """order_id IS NULL OR length(trim(order_id)) = 0 OR revision IS NULL OR revision < 1
                   OR business_day IS NULL OR channel IS NULL OR net_cents IS NULL OR net_cents < 0
                   OR status IS NULL OR status NOT IN ('paid','void')"""
        if not frame.take(1) or frame.where((F.col("channel") != expected) | F.expr(wrong)).take(1):
            raise ValueError("Invalid order in the " + expected + " snapshot.")
        return frame
    history = source(shop, "shop").unionByName(source(web, "web")).distinct().cache()
    try:
        if history.groupBy("channel","order_id","revision").count().where("count > 1").take(1):
            raise ValueError("Conflicting records at a single source revision.")
        latest = Window.partitionBy("channel","order_id").orderBy(F.col("revision").desc())
        paid = history.withColumn("_rank", F.row_number().over(latest)).where("_rank=1 AND status='paid'")
        gold = paid.groupBy(*KEYS).agg(F.count("*").alias("order_count"), F.sum("net_cents").alias("net_cents")).select(*PUBLIC)
        if DeltaTable.isDeltaTable(spark, output):
            latest = DeltaTable.forPath(spark, output).history(1).first()
            if not latest["userMetadata"]:
                raise ValueError("Missing publication metadata on the existing Delta table.")
            previous = json.loads(latest["userMetadata"])["smbSnapshot"]
            if sequence < previous:
                raise ValueError("Stale source snapshot.")
            prior = spark.read.format("delta").load(output)
            if [(f.name, f.dataType) for f in prior.schema] != [(f.name, f.dataType) for f in gold.schema]:
                raise ValueError("Published schema differs from the consumer contract.")
            if sequence == previous:
                if gold.exceptAll(prior).take(1) or prior.exceptAll(gold).take(1):
                    raise ValueError("Different reporting result for the same source snapshot sequence.")
                return False
        (gold.write.format("delta").mode("overwrite")
         .option("userMetadata", json.dumps({"smbSnapshot": sequence})).save(output))
        return True
    finally:
        history.unpersist()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shop", required=True)
    parser.add_argument("--web", required=True)
    parser.add_argument("--storage-root", required=True)
    parser.add_argument("--catalog", required=True)
    parser.add_argument("--snapshot", type=int, required=True)
    args = parser.parse_args()
    if not re.fullmatch(r"abfss://smb-reporting@[a-z0-9]{3,24}\.dfs\.core\.windows\.net/", args.storage_root):
        raise ValueError("Supply the deployed reporting storage root.")
    if not re.fullmatch("[a-z][a-z0-9_]{1,62}", args.catalog):
        raise ValueError("Supply the deployed Unity Catalog name.")
    published = args.storage_root + "daily_channel_sales"
    spark = SparkSession.builder.getOrCreate()
    table = f"`{args.catalog}`.reporting.daily_channel_sales"
    if spark.catalog.tableExists(table):
        detail = spark.sql(f"DESCRIBE DETAIL {table}").first()
        if detail["format"] != "delta" or detail["location"].rstrip("/") != published:
            raise ValueError("The catalog table points at a different storage location.")
    publish(spark, args.shop, args.web, published, args.snapshot)
    spark.sql(f"CREATE TABLE IF NOT EXISTS {table} USING DELTA LOCATION '{published}'")
    detail = spark.sql(f"DESCRIBE DETAIL {table}").first()
    if detail["format"] != "delta" or detail["location"].rstrip("/") != published:
        raise ValueError("The catalog table points at a different storage location.")


if __name__ == "__main__":
    main()
