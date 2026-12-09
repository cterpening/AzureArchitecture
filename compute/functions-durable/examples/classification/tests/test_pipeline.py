import base64
from datetime import datetime, timezone
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import sys
import tempfile
from threading import Thread
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch
from uuid import uuid4

from azure.core import MatchConditions
from azure.core.exceptions import ResourceModifiedError
from azure.cosmos.exceptions import CosmosResourceExistsError, CosmosResourceNotFoundError
from azure.storage.blob import BlobServiceClient
import requests

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import function_app
from submit import submit
from workflow import API_VERSION, Classifier, MAX_BYTES, Pipeline, SCOPE, command, page_manifest


MESSAGE = {"blob": "packet.pdf", "etag": '"0xCAFE"'}
SOURCE = command(MESSAGE, "intake-v1")
RESULT = {
    "pages": [{"pageNumber": 1}, {"pageNumber": 2}, {"pageNumber": 3}],
    "documents": [
        {"docType": "invoice", "confidence": 0.98, "boundingRegions": [{"pageNumber": 1}, {"pageNumber": 2}]},
        {"docType": "permit", "confidence": 0.65, "boundingRegions": [{"pageNumber": 3}]},
    ],
}


class MemoryManifests:
    def __init__(self):
        self.items = {}

    def read_item(self, item, partition_key):
        assert partition_key == item
        if item not in self.items:
            raise CosmosResourceNotFoundError(status_code=404)
        return self.items[item]

    def create_item(self, body):
        if body["id"] in self.items:
            raise CosmosResourceExistsError(status_code=409)
        self.items[body["id"]] = body


class PipelineTests(unittest.TestCase):
    def test_registered_triggers_and_source_key(self):
        binding_types = {f.get_function_name(): {binding.type for binding in f.get_bindings()}
                         for f in function_app.app.get_functions()}
        self.assertEqual(binding_types, {"receive_document": {"serviceBusTrigger", "durableClient"},
                                        "classify_document": {"orchestrationTrigger"},
                                        "start_classification": {"activityTrigger"},
                                        "finish_classification": {"activityTrigger"}})
        self.assertEqual(command(dict(MESSAGE, etag="0xCAFE"), "intake-v1"), SOURCE)
        self.assertNotEqual(command(MESSAGE, "intake-v2")["id"], SOURCE["id"])
        for bad in [dict(MESSAGE, blob="../x.pdf"), dict(MESSAGE, etag="*"), dict(MESSAGE, url="https://example.org")]:
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                command(bad, "intake-v1")

    def test_split_result_and_incomplete_or_overlapping_pages(self):
        docs = page_manifest(SOURCE, RESULT)["documents"]
        self.assertEqual([(d["route"], d["pages"]) for d in docs], [("classified", [1, 2]), ("review", [3])])
        for regions in ([], [{"pageNumber": 4}], [{"pageNumber": 2}]):
            invalid = dict(RESULT, documents=[RESULT["documents"][0], dict(RESULT["documents"][1], boundingRegions=regions)])
            with self.subTest(regions=regions), self.assertRaises(ValueError):
                page_manifest(SOURCE, invalid)

    def test_transport_split_poll_commit_and_duplicate(self):
        operation = str(uuid4())
        seen = []
        class Handler(BaseHTTPRequestHandler):
            def do_POST(self):
                seen.append((self.path, self.headers["Authorization"],
                             json.loads(self.rfile.read(int(self.headers["Content-Length"])))))
                self.send_response(202)
                self.send_header("Operation-Location", endpoint + f"/documentintelligence/documentClassifiers/intake-v1/analyzeResults/{operation}?api-version={API_VERSION}")
                self.end_headers()

            def do_GET(self):
                seen.append(self.path)
                self.send_response(200)
                self.end_headers()
                status = {"status": "running"} if len(seen) == 2 else {"status": "succeeded", "analyzeResult": RESULT}
                self.wfile.write(json.dumps(status).encode())

            def log_message(self, *args):
                pass

        server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        endpoint = f"http://127.0.0.1:{server.server_port}"
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        token = Mock()
        token.get_token.return_value.token = "test"
        incoming = Mock()
        blob = incoming.get_blob_client.return_value
        data = b"%PDF-1.7 synthetic input"
        blob.get_blob_properties.return_value.size = len(data)
        blob.download_blob.return_value.readall.return_value = data
        manifests = MemoryManifests()
        with requests.Session() as session:
            worker = Pipeline(incoming, manifests, Classifier(endpoint, token, session))
            self.assertEqual(worker.begin(SOURCE), operation)
            self.assertIn("split=auto", seen[0][0])
            self.assertEqual(base64.b64decode(seen[0][2]["base64Source"]), data)
            self.assertEqual(seen[0][1], "Bearer test")
            task = {"source": SOURCE, "operation": operation}
            self.assertFalse(worker.finish(task))
            self.assertTrue(worker.finish(task))
            original = manifests.items[SOURCE["id"]]
            self.assertTrue(worker.finish(task))
            self.assertIs(manifests.items[SOURCE["id"]], original)
            self.assertIsNone(worker.begin(SOURCE))
        self.assertIn(f"/analyzeResults/{operation}", seen[1])
        token.get_token.assert_called_with(SCOPE)
        guard = {"etag": SOURCE["etag"], "match_condition": MatchConditions.IfNotModified}
        blob.get_blob_properties.assert_called_once_with(**guard)
        blob.download_blob.assert_called_once_with(**guard)

    def test_oversized_stale_and_foreign_data_cannot_be_published(self):
        incoming, classifier = Mock(), Mock()
        blob = incoming.get_blob_client.return_value
        blob.get_blob_properties.return_value.size = MAX_BYTES + 1
        worker = Pipeline(incoming, MemoryManifests(), classifier)
        with self.assertRaises(ValueError):
            worker.begin(SOURCE)
        blob.get_blob_properties.side_effect = ResourceModifiedError("Changed")
        with self.assertRaises(ResourceModifiedError):
            worker.begin(SOURCE)
        classifier.start.assert_not_called()
        session = Mock()
        session.request.return_value.status_code = 202
        session.request.return_value.headers = {"Operation-Location": "https://example.invalid/foreign"}
        with self.assertRaisesRegex(ValueError, "endpoint"):
            Classifier("https://intake.example", Mock(), session).start("intake-v1", b"doc")

    def test_durable_timer_retry_replay_and_timeout(self):
        context = Mock()
        context.get_input.return_value = SOURCE
        context.current_utc_datetime = datetime.now(timezone.utc)
        context.call_activity_with_retry.side_effect = lambda name, retry, data: (name, retry.max_number_of_attempts)
        context.create_timer.side_effect = lambda when: ("timer", when)
        gen = function_app.orchestrate(context)
        self.assertEqual(next(gen), ("start_classification", 3))
        self.assertEqual(gen.send("operation"), ("finish_classification", 3))
        self.assertEqual(gen.send(False)[0], "timer")
        self.assertEqual(gen.send(None), ("finish_classification", 3))
        with self.assertRaises(StopIteration) as done:
            gen.send(True)
        self.assertEqual(done.exception.value, SOURCE["id"])
        gen = function_app.orchestrate(context)
        next(gen)
        with self.assertRaises(StopIteration):
            gen.send(None)
        gen = function_app.orchestrate(context)
        next(gen)
        gen.send("operation")
        _, first_timer = gen.send(False)
        context.current_utc_datetime = first_timer.replace(year=first_timer.year + 1)
        with self.assertRaises(TimeoutError):
            gen.send(None)

    @unittest.skipUnless(os.getenv("CLASSIFICATION_TEST_STORAGE"), "set a disposable Azurite connection string")
    def test_real_blob_upload_resubmit_and_etag_guard(self):
        connection = os.environ["CLASSIFICATION_TEST_STORAGE"]
        if "127.0.0.1" not in connection or "core.windows.net" in connection:
            self.fail("Use only a disposable loopback Azurite endpoint.")
        with BlobServiceClient.from_connection_string(connection) as service, tempfile.TemporaryDirectory() as tmp:
            incoming = service.create_container("test" + uuid4().hex)
            try:
                sender = Mock()
                path = Path(tmp) / "sample.pdf"
                path.write_bytes(b"%PDF-1.7 fixture")
                name, etag = submit(path, incoming, sender)
                self.assertEqual(submit(path, incoming, sender), (name, etag))
                message = json.loads(str(sender.send_messages.call_args.args[0]))
                source = command(message, "intake-v1")
                classifier = Mock()
                worker = Pipeline(incoming, MemoryManifests(), classifier)
                worker.begin(source)
                classifier.start.assert_called_once_with("intake-v1", path.read_bytes())
                incoming.upload_blob(name, b"later", overwrite=True)
                with self.assertRaises(ResourceModifiedError):
                    worker.begin(source)
            finally:
                incoming.delete_container()


class TriggerTests(unittest.IsolatedAsyncioTestCase):
    async def test_queue_command_is_forwarded_without_document_bytes(self):
        trigger = function_app.receive_document.build().get_user_function()
        binding = json.dumps({"taskHubName": "Test", "creationUrls": {}, "managementUrls": {}})
        message = SimpleNamespace(get_body=lambda: json.dumps(MESSAGE).encode())
        with patch.dict(os.environ, {"CLASSIFIER_ID": "intake-v1"}), patch.object(
            function_app.df.DurableOrchestrationClient, "start_new", autospec=True
        ) as start:
            await trigger(message=message, client=binding)
        self.assertEqual(start.await_args.args[1:], ("classify_document",))
        self.assertEqual(start.await_args.kwargs, {"client_input": SOURCE})


if __name__ == "__main__":
    unittest.main()
