"""Exercise synthetic post-call reporting and hybrid retrieval over loopback HTTP."""
import base64
import copy
from hashlib import sha256
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO
import json
import os
from pathlib import Path
import sys
import threading
import unittest
from urllib.parse import urlsplit, parse_qs
from uuid import uuid4
import wave

from azure.ai.contentunderstanding import ContentUnderstandingClient
from azure.core.credentials import AzureKeyCredential
from azure.core.exceptions import HttpResponseError, ResourceNotFoundError
from azure.search.documents import SearchClient
from azure.storage.blob import BlobServiceClient
from openai import OpenAI

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import calls


def synthetic_wav():
    audio = BytesIO()
    with wave.open(audio, "wb") as stream:
        stream.setparams((1, 2, 8000, 0, "NONE", "not compressed"))
        stream.writeframes(bytes(32000))
    return audio.getvalue()


FIELDS = {
    "Summary": {"type": "string", "valueString": "The agent confirmed the sample order."},
    "Sentiment": {"type": "string", "valueString": "Positive"},
    "Topics": {"type": "array", "valueArray": [{"type": "string", "valueString": "delivery"}]},
    "Companies": {"type": "array", "valueArray": [{"type": "string", "valueString": "Example"}]},
}
PHRASES = [
    {"speaker": "Customer", "startTimeMs": 0, "endTimeMs": 750, "text": "When is delivery?"},
    {"speaker": "Agent", "startTimeMs": 850, "endTimeMs": 1900, "text": "Your order arrives Tuesday."},
]
RESULT = {"analyzerId": calls.ANALYZER, "apiVersion": "2025-11-01", "contents": [
    {"kind": "audioVisual", "fields": FIELDS, "transcriptPhrases": PHRASES},
]}


class Endpoint(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, status, body, **headers):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        for key, value in headers.items():
            self.send_header(key, value)
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if "/analyzerResults/" not in self.path:
            return self.reply(404, {})
        self.reply(200, {"id": "local-call", "status": "Succeeded", "result": RESULT})

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        path = urlsplit(self.path).path
        self.server.events.append((self.path, body))
        if path.endswith("/prebuilt-callCenter:analyze"):
            self.reply(202, {}, **{"Operation-Location": f"http://127.0.0.1:{self.server.server_port}/contentunderstanding/analyzerResults/local-call"})
        elif path.endswith("/embeddings"):
            self.reply(200, {"data": [{"index": j, "object": "embedding", "embedding": [0.1] * calls.DIMENSIONS}
                                      for j in reversed(range(len(body["input"])))],
                             "model": "call-embeddings", "object": "list", "usage": {"total_tokens": 4, "prompt_tokens": 4}})
        elif path.endswith("/index") or path.endswith("/search.index"):
            values = []
            for i, doc in enumerate(body["value"]):
                ok = not self.server.partial or i == 0
                if ok:
                    self.server.docs[doc["id"]] = doc
                values.append({"key": doc["id"], "status": ok, "statusCode": 200 if ok else 400})
            self.reply(207 if self.server.partial else 200, {"value": values})
        elif path.endswith("/search") or path.endswith("search.post.search"):
            self.reply(200, {"value": [dict(doc, **{"@search.score": 1}) for doc in self.server.docs.values()]})
        else:
            self.reply(404, {"error": {"code": "UnknownRoute", "message": path}})


class Workflow(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), Endpoint)
        thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        thread.start()
        cls.addClassCleanup(cls.server.server_close)
        cls.addClassCleanup(cls.server.shutdown)
        url = f"http://127.0.0.1:{cls.server.server_port}"
        key = AzureKeyCredential("local-test-only")
        cls.content = ContentUnderstandingClient(url, key, polling_interval=0)
        cls.search = SearchClient(url, calls.INDEX, key)
        cls.openai = OpenAI(base_url=url + "/openai/v1/", api_key="local-test-only", max_retries=0)
        for client in (cls.content, cls.search, cls.openai):
            cls.addClassCleanup(client.close)

    def setUp(self):
        self.server.events, self.server.docs, self.server.partial = [], {}, False
        self.audio = synthetic_wav()
        self.digest = sha256(self.audio).hexdigest()
        self.name = self.digest + ".wav"

    def test_sdk_post_call_report(self):
        report = calls.analyze(self.content, self.name, self.audio)
        path, payload = self.server.events[0]
        params = parse_qs(urlsplit(path).query)
        self.assertIn("geography", params["processingLocation"])
        self.assertEqual(params["api-version"], ["2025-11-01"])
        self.assertEqual(base64.b64decode(payload["inputs"][0]["data"]), self.audio)
        self.assertEqual(payload["modelDeployments"]["prebuilt-analyzer-completion"], "chat-model")
        segment = report["segments"][0]
        self.assertEqual((segment["summary"], segment["sentiment"], segment["topics"]),
                         (FIELDS["Summary"]["valueString"], "Positive", ["delivery"]))
        self.assertEqual(segment["fields"]["Companies"], FIELDS["Companies"])
        self.assertEqual(segment["phrases"][1]["startMs"], 850)

    def test_sdk_hybrid_query_with_citations(self):
        calls.index_report(calls.transcript(self.name, RESULT), self.openai, self.search)
        docs = list(self.server.docs.values())
        self.assertEqual([d["id"] for d in docs], [self.digest + "-0", self.digest + "-1"])
        self.assertEqual(len(docs[0]["vector"]), calls.DIMENSIONS)
        self.assertEqual(docs[1]["topics"], ["delivery"])
        hits = calls.query("delivery date", self.openai, self.search)
        search_body = self.server.events[-1][1]
        self.assertEqual(search_body["search"], "delivery date")
        self.assertEqual(search_body["vectorQueries"][0]["fields"], "vector")
        self.assertEqual(search_body["vectorQueries"][0]["kind"], "vector")
        self.assertEqual((hits[1]["recording"], hits[1]["speaker"], hits[1]["startMs"], hits[1]["endMs"],
                          hits[1]["text"]), (self.name, "Agent", 850, 1900, "Your order arrives Tuesday."))

    def test_reject_missing_summary_or_citations(self):
        for mutator in (lambda s: s["fields"].pop("Summary"), lambda s: s["transcriptPhrases"][0].pop("speaker"),
                        lambda s: s["transcriptPhrases"][1].update(endTimeMs=20)):
            result = copy.deepcopy(RESULT)
            mutator(result["contents"][0])
            with self.assertRaises(ValueError):
                calls.transcript(self.name, result)

    def test_schema_and_compatibility_check(self):
        index = calls.schema()
        field = next(f for f in index.fields if f.name == "vector")
        self.assertEqual(field.as_dict()["dimensions"], calls.DIMENSIONS)
        self.assertEqual(field.as_dict()["vectorSearchProfile"], "calls")

        class Existing:
            def get_index(self, name):
                return index

        class New:
            def get_index(self, name):
                raise ResourceNotFoundError("missing")
            def create_index(self, definition):
                self.created = definition

        fresh = New()
        calls.prepare(fresh)
        self.assertEqual(fresh.created.name, calls.INDEX)
        calls.prepare(Existing())
        field.vector_search_dimensions = 999
        with self.assertRaisesRegex(ValueError, "vector"):
            calls.prepare(Existing())

    @unittest.skipUnless(os.getenv("CONVERSATION_TEST_STORAGE"), "Set CONVERSATION_TEST_STORAGE to a local Azurite Blob connection.")
    def test_azurite_recovery_and_completed_replay(self):
        with BlobServiceClient.from_connection_string(os.environ["CONVERSATION_TEST_STORAGE"]) as storage:
            if urlsplit(storage.url).hostname not in {"127.0.0.1", "localhost", "::1"}:
                self.fail("CONVERSATION_TEST_STORAGE must use a loopback Azurite Blob endpoint.")
            inputs = storage.create_container("input" + uuid4().hex)
            insights = storage.create_container("out" + uuid4().hex)
            try:
                blob = inputs.get_blob_client(self.name)
                blob.upload_blob(self.audio)
                props = next(iter(inputs.list_blobs()))
                args = (blob, props, insights, self.content, self.openai, self.search)
                self.server.partial = True
                with self.assertRaisesRegex(RuntimeError, "every passage"):
                    calls.process(*args)
                self.assertTrue(insights.get_blob_client("v1/" + self.digest + ".json").exists())
                self.assertFalse(insights.get_blob_client("v1/" + self.digest + ".indexed").exists())
                self.server.partial = False
                self.server.events.clear()
                calls.process(*args)
                self.assertEqual(len(self.server.docs), 2)
                self.assertFalse(any("analyze" in path for path, _ in self.server.events))
                self.server.events.clear()
                calls.process(*args)
                self.assertFalse(self.server.events)
                self.server.docs.clear()
                calls.process(*args, reindex=True)
                self.assertEqual(len(self.server.docs), 2)
                invalid = inputs.get_blob_client("0" * 64 + ".wav")
                invalid.upload_blob(self.audio)
                stale = invalid.get_blob_properties()
                with self.assertRaisesRegex(ValueError, "content-addressed"):
                    calls.process(invalid, stale, insights, self.content, self.openai, self.search)
                invalid.upload_blob(b"changed", overwrite=True)
                with self.assertRaises(HttpResponseError) as changed:
                    calls.process(invalid, stale, insights, self.content, self.openai, self.search)
                self.assertEqual(changed.exception.status_code, 412)
            finally:
                inputs.delete_container()
                insights.delete_container()
