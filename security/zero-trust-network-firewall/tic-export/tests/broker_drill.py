"""Exercise allow, denial and missing receipts over a real local Kafka broker."""

import json
import socket
import subprocess
import sys
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path
from uuid import uuid4

from kafka import KafkaConsumer, KafkaProducer, TopicPartition
from kafka.errors import KafkaTimeoutError, KafkaConnectionError
from kafka.admin import KafkaAdminClient, NewTopic

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from receipt import Witness

IMAGE = "apache/kafka@sha256:0bc1bb2478f45b6cea78864df86acdc11e8df2c5172477819a4d12942cbe5d40"


def main():
    name = "tic-receipts-" + uuid4().hex[:12]
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    bootstrap = f"127.0.0.1:{port}"
    config = {
        "KAFKA_NODE_ID": "1",
        "KAFKA_PROCESS_ROLES": "broker,controller",
        "KAFKA_LISTENERS": "PLAINTEXT://:9092,CONTROLLER://:9093",
        "KAFKA_ADVERTISED_LISTENERS": "PLAINTEXT://" + bootstrap,
        "KAFKA_CONTROLLER_LISTENER_NAMES": "CONTROLLER",
        "KAFKA_INTER_BROKER_LISTENER_NAME": "PLAINTEXT",
        "KAFKA_LISTENER_SECURITY_PROTOCOL_MAP": "CONTROLLER:PLAINTEXT,PLAINTEXT:PLAINTEXT",
        "KAFKA_CONTROLLER_QUORUM_VOTERS": "1@localhost:9093",
        "KAFKA_OFFSETS_TOPIC_REPLICATION_FACTOR": "1",
    }
    args = ["docker", "run", "-d", "--rm", "--name", name, "-p", bootstrap + ":9092"]
    for key, value in config.items():
        args += ["-e", key + "=" + value]
    subprocess.run(args + [IMAGE], check=True, capture_output=True)
    try:
        for attempt in range(30):
            try:
                admin = KafkaAdminClient(
                    bootstrap_servers=bootstrap, request_timeout_ms=4000
                )
                break
            except (KafkaTimeoutError, KafkaConnectionError):
                if attempt == 29:
                    raise
                time.sleep(1)
        topic = "tic-firewall-pilot"
        admin.create_topics(
            [
                NewTopic(
                    topic,
                    num_partitions=2,
                    replication_factor=1,
                    topic_configs={"message.timestamp.type": "LogAppendTime"},
                )
            ]
        )
        admin.close()
        now = datetime.now(timezone.utc)
        profile = json.loads((ROOT / "profile.example.json").read_text())
        profile.update(
            start=(now - timedelta(seconds=10)).isoformat(),
            end=(now + timedelta(minutes=1)).isoformat(),
        )
        witness = Witness(profile)

        def record(label):
            f = profile["flows"][label]
            msg = "{protocol} request from {source}:{sport} to {destination}:{dport}. Action: {action}.".format(
                **f
            )
            return {
                "resourceId": profile["firewall_id"],
                "time": now.isoformat(),
                "category": "AzureFirewallNetworkRule",
                "properties": {"msg": msg},
            }

        allow, deny = record("approved"), record("blocked")
        wrong = dict(deny, resourceId=deny["resourceId"] + "-other")
        stale = dict(deny, time=(now - timedelta(hours=1)).isoformat())
        wrong_port = dict(
            deny,
            properties={"msg": deny["properties"]["msg"].replace(":50121", ":50124")},
        )
        producer = KafkaProducer(bootstrap_servers=bootstrap, acks="all")
        for rows in ([allow, wrong, stale, wrong_port], [allow], [deny]):
            producer.send(
                topic, json.dumps({"records": rows}).encode(), partition=0
            ).get(timeout=10)
        producer.close()
        consumer = KafkaConsumer(
            bootstrap_servers=bootstrap,
            group_id=None,
            enable_auto_commit=False,
            consumer_timeout_ms=10000,
        )
        partition = TopicPartition(topic, 0)
        consumer.assign([partition])
        consumer.seek_to_beginning(partition)
        try:
            for message in consumer:
                when = datetime.fromtimestamp(message.timestamp / 1000, timezone.utc)
                witness.observe(message.value, message.partition, message.offset, when)
                report = witness.report("local-kafka", topic)
                if message.offset < 2:
                    assert not report["complete"] and report["missing"] == ["blocked"]
                else:
                    assert (
                        report["complete"]
                        and report["receipts"]["approved"]["position"] == "0"
                    )
                    assert report["receipts"]["blocked"]["position"] == "2"
                    break
            else:
                raise AssertionError("Expected three records at the destination.")
        finally:
            consumer.close()
        other = Witness(profile)
        other.observe(
            json.dumps({"records": [allow, deny]}), 0, 0, now + timedelta(hours=2)
        )
        assert not other.received
        print(json.dumps(report))
    finally:
        subprocess.run(["docker", "rm", "-f", name], capture_output=True, check=True)


if __name__ == "__main__":
    main()
