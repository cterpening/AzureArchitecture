"""Use local Blob, Queue and Cosmos emulators with an HTTP Content Understanding fixture."""
import base64
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import struct
import sys
from threading import Thread
import unittest
from unittest.mock import patch
import uuid
import zlib

import azure.functions as func
from azure.core.exceptions import ResourceExistsError
from azure.cosmos import CosmosClient, PartitionKey
from azure.storage.blob import BlobServiceClient, ContentSettings
from azure.storage.queue import QueueClient
import requests

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "app"))
import function_app
from processing import API, BlobSource, CosmosIndex, SUBJECT, Understanding, source_record

BLOB_URL = "http://127.0.0.1:18100/devstoreaccount1"
QUEUE_URL = "http://127.0.0.1:18101/devstoreaccount1"
COSMOS_URL = "http://127.0.0.1:18082"
# Public, fixed credentials used by Microsoft's development emulators.
AZURITE_KEY = "Eby8vdM02xNOcqFlqUwJPLlmEtlCDXJ1OUzFT50uSRZ6IFsuFq2UVErCz4I6tq/K1SZFPTOtr/KBHBeksoGMGw=="
COSMOS_KEY = "C2y6yDjf5/R+ob0N8A7Cgv30VRDJIWEHLM+4QDU5DE2nQ9nDuVTqobD4b8mGGyPMbIZnqyMsEcaGQy67XIw/Jw=="
TOPIC = "/subscriptions/test/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/catalog"


def mug_png():
    def chunk(name, data):
        return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))
    rows = bytearray()
    for y in range(32):
        rows.append(0)
        for x in range(32):
            mug = 5 <= x <= 20 and 9 <= y <= 24
            handle = 20 <= x <= 26 and 11 <= y <= 19 and (x >= 24 or y in {11, 12, 18, 19})
            rows.extend((28, 60, 180) if mug or handle else (240, 235, 230))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">2I5B", 32, 32, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))


@contextmanager
def foundry_fixture(received, responses):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_POST(self):
            assert self.path.endswith(f":analyze?api-version={API}")
            assert self.headers["Authorization"] == "Bearer local-fixture"
            data = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            payload = base64.b64decode(data["inputs"][0]["data"], validate=True)
            received.append((self.path.split("/")[-1].split(":")[0], payload))
            self.send_response(202)
            self.send_header("Operation-Location", endpoint + f"/contentunderstanding/analyzerResults/op{len(received)}?api-version={API}")
            self.end_headers()

        def do_GET(self):
            assert self.path.startswith("/contentunderstanding/analyzerResults/op")
            assert self.headers["Authorization"] == "Bearer local-fixture"
            code, result = responses.pop(0)
            self.send_response(code)
            self.end_headers()
            self.wfile.write(json.dumps(result).encode())

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        endpoint = f"http://127.0.0.1:{server.server_port}"
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield Understanding(endpoint, lambda: "local-fixture")
        finally:
            server.shutdown()
            thread.join()


class EmulatorCase(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.storage = BlobServiceClient(BLOB_URL, credential=AZURITE_KEY)
        cls.input = cls.storage.get_container_client("content-input")
        try:
            cls.input.create_container()
        except ResourceExistsError:
            pass
        cls.cosmos = CosmosClient(COSMOS_URL, credential=COSMOS_KEY, enable_endpoint_discovery=False)
        cls.db = cls.cosmos.create_database("test-" + uuid.uuid4().hex)
        cls.catalog = cls.db.create_container("catalog", partition_key=PartitionKey("/id"))
        cls.queue = QueueClient(QUEUE_URL, "test-" + uuid.uuid4().hex, credential=AZURITE_KEY)
        cls.queue.create_queue()
        cls.addClassCleanup(cls.cosmos.delete_database, cls.db)
        cls.addClassCleanup(cls.queue.delete_queue)

    def upload(self, name, data, mime):
        blob = self.input.get_blob_client(name)
        props = blob.upload_blob(data, overwrite=True, content_settings=ContentSettings(content_type=mime))
        return {"id": str(uuid.uuid4()), "eventType": "Microsoft.Storage.BlobCreated", "topic": TOPIC,
                "subject": SUBJECT + name, "data": {"eTag": props["etag"].strip('"'), "url": blob.url}}

    def deliver(self, event, ai, encoded=False, intake=None):
        body = json.dumps(event)
        self.queue.send_message(base64.b64encode(body.encode()).decode() if encoded else body)
        msg = self.queue.receive_message()
        try:
            with patch.dict(os.environ, {"CONTENT_BLOB_URL": BLOB_URL, "CONTENT_TOPIC": TOPIC}), patch.object(
                function_app, "services", return_value=(BlobSource(self.storage), CosmosIndex(self.catalog), ai, intake)
            ):
                function_app.classify(func.QueueMessage(body=msg.content))
        finally:
            self.queue.delete_message(msg)

    def record(self, event):
        key = source_record(event, BLOB_URL, TOPIC)["id"]
        return self.catalog.read_item(key, key)


class ImageTest(EmulatorCase):
    def test_image_replay_and_recovery(self):
        data = mug_png()
        name = "products/" + uuid.uuid4().hex + " mug.png"
        event = self.upload(name, data, "image/png")
        self.addCleanup(self.input.delete_blob, name)
        success = {"status": "Succeeded", "result": {"contents": [{"kind": "image", "fields": {
            "Category": {"valueString": "Drinkware"}, "Caption": {"valueString": "A blue mug."},
            "Tags": {"valueArray": [{"valueString": "Mug"}, {"valueString": "Blue"}, {"valueString": "mug"}]}}}]}}
        received = []
        with foundry_fixture(received, [(503, {}), (200, success)]) as ai:
            with self.assertRaises(requests.HTTPError):
                self.deliver(event, ai)
            self.assertEqual(self.record(event)["state"], "analyzing")
            self.deliver(dict(event, id="redelivery"), ai, encoded=True)
            row = self.record(event)
            self.assertEqual(row["source"]["eventId"], event["id"])
            self.assertEqual(row["source"]["etag"], event["data"]["eTag"])
            self.assertEqual(row["metadata"], {"category": "Drinkware", "caption": "A blue mug.", "tags": ["blue", "mug"]})
            self.deliver(event, ai)
            self.assertEqual(self.record(event)["_etag"], row["_etag"])
        self.assertEqual(received, [("product-image-v1", data)])

    def test_overwrite_and_invalid_image(self):
        name = uuid.uuid4().hex + ".png"
        old = self.upload(name, mug_png(), "image/png")
        latest = self.upload(name, b"invalid", "image/png")
        self.addCleanup(self.input.delete_blob, name)
        with foundry_fixture([], []) as ai:
            self.deliver(old, ai)
            self.deliver(latest, ai)
        self.assertEqual(self.record(old)["state"], "superseded")
        self.assertEqual(self.record(latest)["state"], "rejected")
        self.assertNotEqual(self.record(old)["id"], self.record(latest)["id"])


if __name__ == "__main__":
    unittest.main()
