"""Ingest measurements into Cosmos, relay them to Kafka, and checkpoint event-time processing in PostgreSQL."""
import argparse
from datetime import datetime, timezone
from decimal import Decimal, InvalidOperation
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import logging
import os
from pathlib import Path
import re
import secrets
import time
from uuid import UUID

from azure.cosmos import CosmosClient, exceptions
from azure.identity import DefaultAzureCredential
from confluent_kafka import Consumer, KafkaError, OFFSET_BEGINNING, Producer
import psycopg


TOPIC = os.getenv("KAFKA_TOPIC", "sensor-readings")


def normalize(body):
    event = str(UUID(body["id"]))
    sensor = body["sensorId"]
    if not re.fullmatch(r"[A-Za-z0-9_.-]{1,96}", sensor):
        raise ValueError("Invalid sensor ID")
    instant = datetime.fromisoformat(body["eventAt"].replace("Z", "+00:00"))
    if instant.tzinfo is None:
        raise ValueError("eventAt requires a UTC offset")
    value = Decimal(str(body["temperature"]))
    if not value.is_finite() or not Decimal("-273.15") <= value <= 2000 or value.as_tuple().exponent < -6:
        raise ValueError("temperature must be within -273.15 to 2000 °C with at most six decimal places")
    return {"id": event, "sensorId": sensor, "eventAt": instant.astimezone(timezone.utc).isoformat(),
            "temperature": format(value.normalize(), "f")}


def cosmos():
    key = os.getenv("COSMOS_TEST_KEY")
    if key and os.getenv("LOCAL_TEST") != "1":
        raise ValueError("The emulator key is restricted to the local drill")
    client = CosmosClient(os.environ["COSMOS_ENDPOINT"], key or DefaultAzureCredential(), enable_endpoint_discovery=False)
    return client.get_database_client("sensorstream").get_container_client("readings")


def ingest():
    container = cosmos()
    token = os.environ["INGEST_TOKEN"]
    if len(token) < 32:
        raise ValueError("Configure a random ingress token of at least 32 characters")

    class Handler(BaseHTTPRequestHandler):
        def reply(self, code, message):
            data = json.dumps({"status": message}).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def do_GET(self):
            self.reply(200 if self.path == "/health" else 404, "ready" if self.path == "/health" else "unknown")

        def do_POST(self):
            if self.path != "/readings":
                return self.reply(404, "unknown")
            if not secrets.compare_digest(self.headers.get("Authorization", ""), "Bearer " + token):
                return self.reply(401, "unauthorized")
            try:
                length = int(self.headers.get("Content-Length", "0"))
                if not 0 < length <= 16384:
                    return self.reply(413, "invalid reading length")
                reading = normalize(json.loads(self.rfile.read(length)))
            except (ValueError, TypeError, KeyError, InvalidOperation):
                return self.reply(400, "invalid reading")
            try:
                container.create_item(dict(reading, forwarded=False))
            except exceptions.CosmosResourceExistsError:
                prior = container.read_item(reading["id"], partition_key=reading["sensorId"])
                if normalize(prior) == reading:
                    return self.reply(200, "already accepted")
                return self.reply(409, "event identity reused with different payload")
            except exceptions.CosmosHttpResponseError:
                return self.reply(503, "source unavailable")
            self.reply(201, "accepted")

    ThreadingHTTPServer(("0.0.0.0", 8080), Handler).serve_forever()


def broker():
    return json.loads(os.environ["KAFKA_CONFIG"])


def relay():
    container = cosmos()
    producer = Producer({**broker(), "enable.idempotence": True, "acks": "all", "message.timeout.ms": 15000})
    while True:
        # A bounded page allows new work to progress after a pod restart without a volatile cursor.
        batch = list(container.query_items("SELECT TOP 50 * FROM c WHERE c.forwarded = false",
                                           enable_cross_partition_query=True))
        for item in batch:
            reading = normalize(item)
            confirmations = []
            producer.produce(TOPIC, key=reading["sensorId"], value=json.dumps(reading),
                             on_delivery=lambda error, _msg: confirmations.append(error))
            if producer.flush(20) or confirmations != [None]:
                raise RuntimeError(f"Kafka delivery failed: {confirmations}")
            container.patch_item(item["id"], item["sensorId"], [{"op": "set", "path": "/forwarded", "value": True}])
        if not batch:
            time.sleep(.4)


def project(db, message):
    key = message.topic(), message.partition(), message.offset()
    data = message.value().decode("utf-8", errors="replace")
    with db.transaction():
        reason = None
        try:
            row = normalize(json.loads(data))
        except (ValueError, TypeError, KeyError, InvalidOperation) as exc:
            reason = str(exc)
        if reason is None:
            values = row["sensorId"], row["id"], row["eventAt"], row["temperature"]
            inserted = db.execute("""insert into sensor_readings values(%s,%s,%s,%s)
                                     on conflict do nothing returning event_id""", values).fetchone()
            if not inserted and not db.execute("""select 1 from sensor_readings
                    where sensor_id=%s and event_id=%s and event_at=%s and temperature=%s""", values).fetchone():
                reason = "conflicting reading identity"
        if reason:
            db.execute("insert into sensor_conflicts values(%s,%s,%s,%s,%s) on conflict do nothing", (*key, data, reason))
        db.execute("""insert into sensor_offsets values(%s,%s,%s)
                      on conflict(topic,partition) do update set next_offset=greatest(sensor_offsets.next_offset, excluded.next_offset)""",
                   (key[0], key[1], key[2] + 1))


def process():
    with psycopg.connect(os.environ["PG_DSN"], autocommit=True) as db:
        consumer = Consumer({**broker(), "group.id": os.environ["KAFKA_GROUP"], "enable.auto.commit": False,
                             "enable.auto.offset.store": False, "auto.offset.reset": "error"})

        def assign(client, partitions):
            for partition in partitions:
                row = db.execute("select next_offset from sensor_offsets where topic=%s and partition=%s",
                                 (partition.topic, partition.partition)).fetchone()
                partition.offset = row[0] if row else OFFSET_BEGINNING
            client.assign(partitions)

        consumer.subscribe([TOPIC], on_assign=assign)
        try:
            while True:
                message = consumer.poll(1)
                if message is None:
                    continue
                if message.error():
                    if message.error().code() == KafkaError._PARTITION_EOF:
                        continue
                    raise RuntimeError(message.error())
                project(db, message)
                consumer.commit(message=message, asynchronous=False)
        finally:
            consumer.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("role", choices=["ingest", "relay", "process", "schema"])
    role = parser.parse_args().role
    if role == "schema":
        with psycopg.connect(os.environ["PG_DSN"]) as db:
            db.execute(Path(__file__).with_name("schema.sql").read_text())
    else:
        {"ingest": ingest, "relay": relay, "process": process}[role]()


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO)
    main()
