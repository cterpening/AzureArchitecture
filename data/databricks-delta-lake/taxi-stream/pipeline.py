# Databricks notebook source
"""Taxi ride and fare ingestion, event-time correlation and Delta serving tables."""
import json
from hashlib import sha256

from delta.tables import DeltaTable
from pyspark.sql import functions as F


def source(spark, config, kind):
    if config["mode"] == "eventhubs":
        reader = (spark.readStream.format("kafka")
            .option("kafka.bootstrap.servers", config["namespace"] + ".servicebus.windows.net:9093")
            .option("subscribe", config[kind + "_hub"])
            .option("databricks.serviceCredential", config["credential"])
            .option("startingOffsets", "earliest"))
        return reader.load().selectExpr("CAST(value AS STRING) AS payload")
    landing = config["landing"] + "/" + kind
    if config["mode"] == "autoloader":
        return (spark.readStream.format("cloudFiles").option("cloudFiles.format", "text")
                .load(landing).selectExpr("value AS payload"))
    if config["mode"] == "files":
        return spark.readStream.text(landing).selectExpr("value AS payload")
    raise ValueError("Supported input modes are eventhubs, autoloader and files.")


def correlate(spark, config):
    def parsed(kind, fields, timestamp):
        raw = spark.readStream.format("delta").load(config["bronze"] + "/" + kind)
        rows = (raw.select(F.from_json("payload", "version INT, tripId STRING, " + fields).alias("r"))
                .select("r.*").where("version = 1 AND tripId IS NOT NULL AND trim(tripId) <> ''"))
        return rows.withWatermark(timestamp, "20 minutes")
    rides = (parsed("rides", "endedAt TIMESTAMP, zoneId STRING, miles DOUBLE", "endedAt")
             .where("endedAt IS NOT NULL AND zoneId IS NOT NULL AND miles > 0 AND NOT isnan(miles)")
             .alias("r"))
    fares = (parsed("fares", "paidAt TIMESTAMP, cents LONG, tipCents LONG", "paidAt")
             .where("paidAt IS NOT NULL AND cents >= 0 AND tipCents BETWEEN 0 AND cents").alias("f"))
    match = F.expr("r.tripId = f.tripId AND f.paidAt >= r.endedAt AND f.paidAt <= r.endedAt + INTERVAL 15 MINUTES")
    zones = spark.read.schema("zoneId STRING, neighborhood STRING").option("header", True).csv(config["zones"])
    return (rides.join(fares, match, "inner")
            .select("r.tripId", "r.endedAt", "f.paidAt", "r.zoneId", "r.miles", "f.cents", "f.tipCents")
            .join(F.broadcast(zones), "zoneId", "inner").where("neighborhood IS NOT NULL")
            .select("tripId", "endedAt", "paidAt", "zoneId", "neighborhood", "miles", "cents", "tipCents"))


def run(spark, config):
    spark.conf.set("spark.sql.session.timeZone", "UTC")
    checkpoints = config["checkpoints"].rstrip("/")
    for kind in ("rides", "fares"):
        (source(spark, config, kind).writeStream.format("delta")
         .option("checkpointLocation", checkpoints + "/bronze-" + kind)
         .trigger(availableNow=True).start(config["bronze"] + "/" + kind).awaitTermination())

    silver = config["silver"] + "/trips"
    joined = correlate(spark, config)
    if not DeltaTable.isDeltaTable(spark, silver):
        spark.createDataFrame([], joined.schema).write.format("delta").mode("ignore").save(silver)
    def write_trips(batch, batch_id):
        # A trip ID identifies one immutable completed ride. Conflicting records in
        # the same batch use the earliest end/payment, then a stable payload order.
        unique = (batch.groupBy("tripId").agg(F.min(F.struct(
            "endedAt", "paidAt", "zoneId", "neighborhood", "miles", "cents", "tipCents")).alias("v"))
            .select("tripId", "v.*"))
        (DeltaTable.forPath(batch.sparkSession, silver).alias("target").merge(unique.alias("source"), "target.tripId = source.tripId")
         .whenNotMatchedInsertAll().execute())
    (joined.writeStream.foreachBatch(write_trips).outputMode("append")
     .option("checkpointLocation", checkpoints + "/join").trigger(availableNow=True).start().awaitTermination())

    version = DeltaTable.forPath(spark, silver).history(1).select("version").first().version
    trips = spark.read.format("delta").option("versionAsOf", version).load(silver)
    gold = (trips.groupBy("zoneId", "neighborhood")
            .agg(F.count("*").alias("trips"), F.sum("tipCents").alias("totalTipCents"),
                 F.avg(F.col("tipCents") / 100.0 / F.col("miles")).alias("meanTipDollarsPerMile")))
    (gold.write.format("delta").mode("overwrite").option("txnAppId", "taxi-gold-v1")
     .option("txnVersion", version).save(config["gold"] + "/neighborhoods"))
    return trips


def serve(trips, container):
    # Upsert all immutable rows from the pinned snapshot. A failed partial
    # publish can be safely retried without a second copy of the trip.
    utc = "yyyy-MM-dd'T'HH:mm:ss.SSSXXX"
    output = trips.withColumn("endedAt", F.date_format("endedAt", utc)).withColumn("paidAt", F.date_format("paidAt", utc))
    for row in output.toLocalIterator():
        item = row.asDict()
        item["id"] = sha256(item["tripId"].encode()).hexdigest()
        container.upsert_item(item)


if "dbutils" in globals():
    dbutils.widgets.text("configuration", "{}")
    settings = json.loads(dbutils.widgets.get("configuration"))
    records = run(spark, settings)
    if settings.get("cosmos"):
        from azure.cosmos import CosmosClient
        target = settings["cosmos"]
        identity = dbutils.credentials.getServiceCredentialsProvider(target["credential"])
        with CosmosClient(target["endpoint"], identity) as client:
            serve(records, client.get_database_client(target["database"]).get_container_client(target["container"]))
