"""Apply PostgreSQL Debezium inventory events in Event Hubs Capture archives to Delta."""
import argparse
from urllib.parse import urlsplit

from delta.tables import DeltaTable
from pyspark.sql import SparkSession, Window
from pyspark.sql import functions as F


TABLE = "item_id STRING, stock BIGINT, deleted BOOLEAN, source_lsn BIGINT, source_order BIGINT"
IMAGE = "STRUCT<item_id:STRING,stock:BIGINT>"
ENVELOPE = (f"op STRING, before {IMAGE}, after {IMAGE}, "
            "source STRUCT<lsn:BIGINT,db:STRING,schema:STRING,table:STRING,snapshot:STRING>, "
            "transaction STRUCT<total_order:BIGINT>")
KEY = ["item_id", "source_lsn", "source_order"]


def check_locations(paths):
    locations = []
    for path in paths:
        parsed = urlsplit(path)
        if parsed.query or parsed.fragment or any(p in (".", "..") for p in parsed.path.split("/")):
            raise ValueError("Use absolute, canonical input, Delta and checkpoint paths.")
        if parsed.scheme == "abfss":
            if "@" not in parsed.netloc or not parsed.path.strip("/"):
                raise ValueError("Specify a directory under the ADLS filesystem.")
        elif parsed.scheme or not parsed.path.startswith("/"):
            raise ValueError("Use abfss:// in Synapse or an absolute local test path.")
        location = (parsed.scheme, parsed.netloc.lower(), parsed.path.rstrip("/") + "/")
        for other in locations:
            if location[:2] == other[:2] and (location[2].startswith(other[2]) or other[2].startswith(location[2])):
                raise ValueError("Capture, Delta and checkpoint directories must be disjoint.")
        locations.append(location)


def run(spark, capture, target, checkpoint, database, schema, table):
    check_locations([capture, target, checkpoint])
    # Each prefix carries exactly one source relation. Leave event time out of ordering.
    source = (spark.readStream.format("avro").schema("Body BINARY")
              .option("recursiveFileLookup", "true").load(capture))
    (DeltaTable.createIfNotExists(spark).location(target).addColumns(spark.createDataFrame([], TABLE).schema)
     .property("delta.minReaderVersion", "1").property("delta.minWriterVersion", "2").execute())

    def apply_batch(raw, _batch_id):
        # Kafka's null tombstone follows a delete event and carries no row change.
        parsed = (raw.where("Body IS NOT NULL")
                  .select(F.from_json(F.col("Body").cast("string"), ENVELOPE).alias("e")))
        op = F.col("e.op")
        image = F.when(op == "d", F.col("e.before")).otherwise(F.col("e.after"))
        changes = parsed.select(image.item_id.alias("item_id"), F.when(op != "d", image.stock).alias("stock"),
                                (op == "d").alias("deleted"), F.col("e.source.lsn").alias("source_lsn"),
                                F.when(op == "r", 0).when(F.col("e.transaction.total_order") >= 1,
                                                         F.col("e.transaction.total_order")).alias("source_order"),
                                ((op.isin("c", "u", "d") | ((op == "r") & F.col("e.source.snapshot").isin("true", "last")))
                                 & (F.col("e.source.db") == database)
                                 & (F.col("e.source.schema") == schema) & (F.col("e.source.table") == table)).alias("from_source"))
        valid = (F.col("from_source") & F.col("item_id").isNotNull() & (F.length(F.trim("item_id")) > 0)
                 & (F.col("source_lsn") >= 0) & (F.col("source_order") >= 0)
                 & (F.col("deleted") | (F.col("stock") >= 0)))
        changes = changes.cache()
        try:
            if changes.where(~F.coalesce(valid, F.lit(False))).take(1):
                raise ValueError("Invalid change envelope, source, row image or transaction position. Check the capture input.")
            rows = changes.drop("from_source").distinct()
            if rows.groupBy(*KEY).count().where("count > 1").take(1):
                raise ValueError("Different changes have the same item and source position.")
            current = DeltaTable.forPath(spark, target)
            match = rows.alias("s").join(current.toDF().alias("t"), KEY)
            if match.where("NOT (s.stock <=> t.stock AND s.deleted = t.deleted)").take(1):
                raise ValueError("Capture conflicts with an already committed change at the same position.")
            order = Window.partitionBy("item_id").orderBy(F.desc("source_lsn"), F.desc("source_order"))
            latest = rows.withColumn("_rank", F.row_number().over(order)).where("_rank = 1").drop("_rank")
            (current.alias("t").merge(latest.alias("s"), "t.item_id = s.item_id")
             .whenMatchedUpdateAll(condition="s.source_lsn > t.source_lsn OR "
                                             "(s.source_lsn = t.source_lsn AND s.source_order > t.source_order)")
             .whenNotMatchedInsertAll().execute())
        finally:
            changes.unpersist()

    (source.writeStream.foreachBatch(apply_batch).option("checkpointLocation", checkpoint)
     .trigger(availableNow=True).start().awaitTermination())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("capture", "target", "checkpoint", "database", "schema", "table"):
        parser.add_argument(key)
    args = parser.parse_args()
    run(SparkSession.builder.getOrCreate(), **vars(args))
