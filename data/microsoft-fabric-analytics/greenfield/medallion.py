"""Load an immutable order batch into three managed Delta tables in the attached lakehouse."""
import re

from pyspark.sql import functions as F
from pyspark.sql.types import IntegerType, LongType, StringType, StructField, StructType
from pyspark.sql.window import Window


ORDER_SCHEMA = StructType([
    StructField("order_id", StringType()), StructField("revision", IntegerType()),
    StructField("region", StringType()), StructField("net_cents", LongType()),
])
BRONZE = "greenfield_orders_bronze"
SILVER = "greenfield_orders_silver"
GOLD = "greenfield_region_gold"


def load_batch(spark, source, batch):
    if not re.fullmatch(r"[A-Za-z0-9_-]{1,64}", batch):
        raise ValueError("Use a stable batch identifier of 1 to 64 letters, digits, underscores or hyphens.")
    rows = spark.read.schema(ORDER_SCHEMA).option("mode", "FAILFAST").json(source)
    invalid = (F.col("order_id").isNull() | (F.trim("order_id") == "") | F.col("revision").isNull()
               | (F.col("revision") < 1) | F.col("region").isNull() | (F.trim("region") == "")
               | F.col("net_cents").isNull())
    if not rows.take(1) or rows.where(invalid).take(1):
        raise ValueError("The input is empty or contains invalid order fields.")
    incoming = rows.withColumn("source_batch", F.lit(batch))
    spark.sql(f"""CREATE TABLE IF NOT EXISTS {BRONZE}
        (order_id STRING, revision INT, region STRING, net_cents BIGINT, source_batch STRING)
        USING DELTA PARTITIONED BY (source_batch)""")
    bronze = spark.table(BRONZE)
    previous = bronze.where(F.col("source_batch") == batch)
    if previous.take(1):
        if incoming.exceptAll(previous).take(1) or previous.exceptAll(incoming).take(1):
            raise ValueError("This batch ID was already published with different source rows.")
    else:
        distinct = bronze.select(*rows.columns).unionByName(rows).distinct()
        if distinct.groupBy("order_id", "revision").count().where("count > 1").take(1):
            raise ValueError("One order revision has conflicting values.")
        incoming.write.format("delta").mode("append").option("txnAppId", "greenfield-" + batch).option("txnVersion", 1).saveAsTable(BRONZE)
    latest = Window.partitionBy("order_id").orderBy(F.desc("revision"), F.asc("source_batch"))
    silver = (spark.table(BRONZE).withColumn("position", F.row_number().over(latest))
              .where("position = 1").drop("position"))
    silver.write.format("delta").mode("overwrite").saveAsTable(SILVER)
    totals = (spark.table(SILVER).groupBy("region")
              .agg(F.count("*").alias("orders"), F.sum("net_cents").alias("net_cents")))
    totals.write.format("delta").mode("overwrite").saveAsTable(GOLD)
    return spark.table(GOLD).orderBy("region")
