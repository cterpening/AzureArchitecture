"""Read OPC UA measurements, buffer them durably and archive ordered Event Hubs deliveries."""
import argparse
import asyncio
from datetime import timezone
import hashlib
import json
import logging
import math
import os
from pathlib import Path
import re
import sqlite3

from asyncua import Client, ua
from asyncua.crypto.security_policies import SecurityPolicyBasic256Sha256
from azure.core.exceptions import ResourceExistsError
from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient
from confluent_kafka import Consumer, KafkaException, Producer


def canonical(value):
    return json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(",", ":"), allow_nan=False)


class Outbox:
    def __init__(self, path):
        self.db = sqlite3.connect(path, timeout=10)
        self.db.execute("PRAGMA journal_mode=WAL")
        self.db.execute("PRAGMA synchronous=FULL")
        self.db.executescript("""
            CREATE TABLE IF NOT EXISTS samples (
                sequence INTEGER PRIMARY KEY AUTOINCREMENT, event_id TEXT UNIQUE, asset TEXT, body TEXT);
            CREATE TABLE IF NOT EXISTS observed (
                asset TEXT, node TEXT, stamp TEXT, value TEXT, PRIMARY KEY (asset, node));
        """)

    def capture(self, asset, tag, sample):
        sample.StatusCode.check()
        if sample.SourceTimestamp is None or sample.Value is None or sample.SourceTimestamp.tzinfo is None:
            raise ValueError("OPC UA measurement lacks a source timestamp or value")
        value = sample.Value.Value
        if type(value) not in (float, int) or not math.isfinite(value):
            raise ValueError("Expected a finite numeric measurement")
        node = canonical([tag["namespaceUri"], tag["identifier"]])
        stamp = sample.SourceTimestamp.astimezone(timezone.utc).isoformat(timespec="microseconds")
        event_id = hashlib.sha256(canonical([asset, node, stamp]).encode()).hexdigest()
        with self.db:
            last = self.db.execute("SELECT stamp, value FROM observed WHERE asset=? AND node=?", (asset, node)).fetchone()
            if last and last[0] == stamp:
                if last[1] != canonical(value):
                    raise ValueError("The source reused a timestamp with a different value")
                return
            queued = self.db.execute("SELECT body FROM samples WHERE event_id=?", (event_id,)).fetchone()
            if queued:
                if json.loads(queued[0])["value"] != value:
                    raise ValueError("The source changed a queued measurement")
                return
            cur = self.db.execute("INSERT INTO samples(event_id, asset) VALUES (?,?)", (event_id, asset))
            event = {"id": event_id, "asset": asset, "namespaceUri": tag["namespaceUri"], "identifier": tag["identifier"],
                     "unit": tag["unit"], "sourceTime": stamp, "value": value, "sequence": cur.lastrowid}
            self.db.execute("UPDATE samples SET body=? WHERE sequence=?", (canonical(event), cur.lastrowid))
            self.db.execute("INSERT OR REPLACE INTO observed VALUES (?,?,?,?)", (asset, node, stamp, canonical(value)))

    def next(self):
        return self.db.execute("SELECT sequence, asset, body FROM samples ORDER BY sequence LIMIT 1").fetchone()

    def acknowledge(self, sequence):
        with self.db:
            self.db.execute("DELETE FROM samples WHERE sequence=?", (sequence,))


def kafka_options(namespace, credential):
    if not re.fullmatch(r"[a-z0-9-]+\.servicebus\.windows\.net", namespace):
        raise ValueError("Provide the Event Hubs namespace hostname in Azure public cloud")

    def token(_config):
        auth = credential.get_token(f"https://{namespace}/.default")
        return auth.token, float(auth.expires_on)

    return {"bootstrap.servers": namespace + ":9093", "security.protocol": "SASL_SSL",
            "sasl.mechanisms": "OAUTHBEARER", "oauth_cb": token}


class Publisher:
    def __init__(self, options, topic):
        self.producer = Producer({**options, "acks": "all", "enable.idempotence": True, "message.timeout.ms": 15000})
        self.topic = topic

    def send(self, asset, body):
        result = []
        self.producer.produce(self.topic, key=asset.encode(), value=body.encode(),
                              on_delivery=lambda err, _msg: result.append(err))
        if self.producer.flush(18) != 0 or not result:
            raise TimeoutError("Broker acknowledgement timed out")
        if result[0] is not None:
            raise KafkaException(result[0])


async def drain_one(outbox, publisher):
    row = outbox.next()
    if row is None:
        return False
    sequence, asset, body = row
    await asyncio.to_thread(publisher.send, asset, body)
    outbox.acknowledge(sequence)
    return True


async def capture_once(client, outbox, cfg):
    for tag in cfg["tags"]:
        namespace = await client.get_namespace_index(tag["namespaceUri"])
        node = client.get_node(ua.NodeId(tag["identifier"], namespace))
        sample = await node.read_data_value()
        try:
            outbox.capture(cfg["asset"], tag, sample)
        except (ValueError, ua.UaStatusCodeError) as error:
            logging.warning("Rejected OPC UA measurement %s: %s", tag["identifier"], error)


async def collect(outbox, cfg):
    while True:
        try:
            client = Client(cfg["opcUrl"])
            client.application_uri = cfg["applicationUri"]
            await client.set_security(SecurityPolicyBasic256Sha256, cfg["clientCertificate"], cfg["clientKey"],
                                      server_certificate=cfg["serverCertificate"])
            async with client:
                while True:
                    await capture_once(client, outbox, cfg)
                    await asyncio.sleep(cfg["sampleSeconds"])
        except (OSError, TimeoutError, ua.UaError) as error:
            logging.warning("OPC UA read failed: %s", error)
            await asyncio.sleep(3)


async def publish(outbox, publisher):
    while True:
        try:
            if not await drain_one(outbox, publisher):
                await asyncio.sleep(0.25)
        except (KafkaException, TimeoutError, BufferError) as error:
            logging.warning("Edge measurement retained: %s", error)
            await asyncio.sleep(3)


def store_delivery(container, message):
    if message.error():
        raise KafkaException(message.error())
    body = message.value()
    event = json.loads(body)
    identity = hashlib.sha256(canonical([event["asset"], canonical([event["namespaceUri"], event["identifier"]]),
                                        event["sourceTime"]]).encode()).hexdigest()
    if identity != event["id"] or message.key() != event["asset"].encode():
        raise ValueError("Measurement identity or partition key is inconsistent")
    blob = container.get_blob_client(f"{identity[:2]}/{identity}.json")
    try:
        blob.upload_blob(body, overwrite=False)
    except ResourceExistsError:
        previous = json.loads(blob.download_blob().readall())
        # A rebuilt gateway can assign a different local sequence to the same physical sample.
        if {k: v for k, v in previous.items() if k != "sequence"} != {k: v for k, v in event.items() if k != "sequence"}:
            raise ValueError("Stored measurement differs from this source event")


async def edge(cfg, credential):
    outbox = Outbox(cfg["outbox"])
    publisher = Publisher(kafka_options(cfg["namespace"], credential), "iot-events")
    try:
        await asyncio.gather(collect(outbox, cfg), publish(outbox, publisher))
    finally:
        outbox.db.close()


def archive(cfg, credential):
    container = BlobServiceClient(cfg["blobUrl"], credential).get_container_client("edge-measurements")
    consumer = Consumer({**kafka_options(cfg["namespace"], credential), "group.id": "industrial-archive",
                         "auto.offset.reset": "earliest", "enable.auto.commit": False})
    consumer.subscribe(["iot-events"])
    try:
        while True:
            message = consumer.poll(1)
            if message is not None:
                store_delivery(container, message)
                consumer.commit(message=message, asynchronous=False)
    finally:
        consumer.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["edge", "archive"])
    parser.add_argument("config", type=Path, nargs="?")
    args = parser.parse_args()
    if args.config:
        configuration = json.loads(args.config.read_text())
    elif args.mode == "archive":
        configuration = {"namespace": os.environ["EVENT_HUB_NAMESPACE"], "blobUrl": os.environ["ARCHIVE_BLOB_URL"]}
    else:
        parser.error("edge mode requires an OPC UA source configuration")
    with DefaultAzureCredential() as identity:
        if args.mode == "edge":
            asyncio.run(edge(configuration, identity))
        else:
            archive(configuration, identity)
