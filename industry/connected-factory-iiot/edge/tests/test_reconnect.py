"""Read a real OPC UA server and exercise loss, restart, duplicate delivery and ordered archival."""
import asyncio
from datetime import datetime, timedelta, timezone
import json
import logging
from pathlib import Path
import socket
import sys
from tempfile import TemporaryDirectory
import time
import unittest
import uuid

from asyncua import Client, Server, ua
from asyncua.crypto.cert_gen import setup_self_signed_certificate
from asyncua.crypto.security_policies import SecurityPolicyBasic256Sha256
from azure.storage.blob import BlobServiceClient
from confluent_kafka import Consumer, KafkaException
from confluent_kafka.admin import AdminClient, NewTopic
from cryptography.x509.oid import ExtendedKeyUsageOID

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from telemetry import Outbox, Publisher, capture_once, drain_one, store_delivery

BROKER = "127.0.0.1:19092"
BLOB = "http://127.0.0.1:18110/devstoreaccount1"
KEY = "Eby8vdM02xNOcqFlqUwJPLlmEtlCDXJ1OUzFT50uSRZ6IFsuFq2UVErCz4I6tq/K1SZFPTOtr/KBHBeksoGMGw=="


class Reconnect(unittest.IsolatedAsyncioTestCase):
    async def test_recovery(self):
        logging.getLogger("asyncua").setLevel(logging.ERROR)
        topic = "opc-" + uuid.uuid4().hex
        opts = {"bootstrap.servers": BROKER}
        admin = AdminClient(opts)
        admin.create_topics([NewTopic(topic, num_partitions=2, replication_factor=1)])[topic].result(15)
        self.addCleanup(lambda: admin.delete_topics([topic])[topic].result(15))
        storage = BlobServiceClient(BLOB, credential=KEY)
        container = storage.get_container_client("test-" + uuid.uuid4().hex)
        container.create_container()
        self.addCleanup(container.delete_container)
        with TemporaryDirectory() as folder:
            path = Path(folder)
            opc = Server()
            await opc.init()
            with socket.socket() as listener:
                listener.bind(("127.0.0.1", 0))
                port = listener.getsockname()[1]
            endpoint = f"opc.tcp://127.0.0.1:{port}"
            opc.set_endpoint(endpoint)
            server_uri, client_uri = "urn:example:press:server", "urn:example:press:gateway"
            await opc.set_application_uri(server_uri)
            for name, uri, usage in (("server", server_uri, ExtendedKeyUsageOID.SERVER_AUTH),
                                     ("client", client_uri, ExtendedKeyUsageOID.CLIENT_AUTH)):
                await setup_self_signed_certificate(path / f"{name}.pem", path / f"{name}.der",
                                                    uri, "localhost", [usage], {"commonName": name})
            await opc.load_certificate(path / "server.der")
            await opc.load_private_key(path / "server.pem")
            opc.set_security_policy([ua.SecurityPolicyType.Basic256Sha256_SignAndEncrypt])
            ns_uri = "urn:example:press:measurements"
            ns = await opc.register_namespace(ns_uri)
            node = await opc.nodes.objects.add_variable(ua.NodeId("DriveTemperature", ns), "DriveTemperature", 0.0)
            cfg = {"asset": "press-" + uuid.uuid4().hex, "tags": [{"namespaceUri": ns_uri, "identifier": "DriveTemperature", "unit": "Cel"}]}
            stamp = datetime.now(timezone.utc)
            spool = path / "edge.db"
            outbox = Outbox(spool)
            async with opc:
                client = Client(endpoint)
                client.application_uri = client_uri
                await client.set_security(SecurityPolicyBasic256Sha256, path / "client.der", path / "client.pem",
                                          server_certificate=path / "server.der")
                async with client:
                    for i, reading in enumerate([61.5, 62.75, 64.25]):
                        await node.write_value(ua.DataValue(ua.Variant(reading, ua.VariantType.Double),
                                                            SourceTimestamp=stamp + timedelta(seconds=i)))
                        await capture_once(client, outbox, cfg)
                        if i == 0:
                            unavailable = Publisher({"bootstrap.servers": "127.0.0.1:1", "log_level": 0}, topic)
                            failed = asyncio.create_task(drain_one(outbox, unavailable))
                        await asyncio.sleep(0.05)
                    await capture_once(client, outbox, cfg)
                    self.assertEqual(outbox.db.execute("SELECT count(*) FROM samples").fetchone()[0], 3)
                    with self.assertRaises((KafkaException, TimeoutError)):
                        await failed
            # The first broker write succeeds, but a crash occurs before the SQLite acknowledgement.
            publisher = Publisher(opts, topic)
            _, asset, body = outbox.next()
            await asyncio.to_thread(publisher.send, asset, body)
            outbox.db.close()
            outbox = Outbox(spool)
            while await drain_one(outbox, publisher):
                pass
            outbox.db.close()
            consumer = Consumer({**opts, "group.id": topic, "auto.offset.reset": "earliest", "enable.auto.commit": False})
            consumer.subscribe([topic])
            arrived = []
            try:
                deadline = time.monotonic() + 30
                while len(arrived) < 4 and time.monotonic() < deadline:
                    msg = consumer.poll(1)
                    if msg is not None:
                        store_delivery(container, msg)
                        consumer.commit(message=msg, asynchronous=False)
                        arrived.append(json.loads(msg.value()))
            finally:
                consumer.close()
            self.assertEqual([x["sequence"] for x in arrived], [1, 1, 2, 3])
            self.assertEqual(arrived[0]["id"], arrived[1]["id"])
            rows = sorted([json.loads(container.download_blob(b.name).readall()) for b in container.list_blobs()],
                          key=lambda r: r["sequence"])
            self.assertEqual([r["value"] for r in rows], [61.5, 62.75, 64.25])
            self.assertTrue(all(r["unit"] == "Cel" and r["asset"] == cfg["asset"] for r in rows))


if __name__ == "__main__":
    unittest.main()
