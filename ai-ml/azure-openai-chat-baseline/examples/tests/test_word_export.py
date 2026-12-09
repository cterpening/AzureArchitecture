from contextlib import ExitStack
from copy import deepcopy
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO
import json
from pathlib import Path
import sys
from threading import Thread
import time
import unittest
from unittest.mock import Mock, patch
from zipfile import ZipFile

from azure.core.credentials import AzureKeyCredential
from azure.search.documents import SearchClient
from azure.storage.blob import ContainerClient
from cryptography.hazmat.primitives.asymmetric import rsa
from docx import Document
import jwt
from openai import OpenAI

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import app as chat
import word_export as word


EVIDENCE = {"id": "returns-2026", "title": "Returns policy", "content": "Customers can return goods within 30 days of delivery.", "url": "https://untrusted.invalid/do-not-fetch"}
DRAFT = {"title": "Returns guidance", "sections": [
    {"heading": "Return window", "text": "Customers have 30 days after delivery to return goods.",
     "citations": [{"id": "returns-2026", "quote": "within 30 days of delivery"}]}]}


class WordExportTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.key = rsa.generate_private_key(public_exponent=65537, key_size=2048)

    def setUp(self):
        self.draft = deepcopy(DRAFT)
        self.sources = [dict(EVIDENCE)]
        self.blobs = {}
        self.calls = []
        self.race = False
        self.storage_error = False
        owner = self

        class Handler(BaseHTTPRequestHandler):
            def reply(self, code, data=b"", mime="application/json", extra=()):
                self.send_response(code)
                self.send_header("Content-Length", str(len(data)))
                self.send_header("Content-Type", mime)
                for name, value in extra:
                    self.send_header(name, value)
                self.end_headers()
                self.wfile.write(data)

            def do_POST(self):
                data = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
                if self.path.startswith("/indexes"):
                    owner.calls.append(("search", data))
                    self.reply(200, json.dumps({"value": owner.sources}).encode())
                elif self.path.endswith("/chat/completions"):
                    owner.calls.append(("model", data))
                    self.reply(200, json.dumps({"id": "test", "object": "chat.completion", "created": 1, "model": data["model"],
                                                "choices": [{"index": 0, "finish_reason": "stop", "message": {
                                                    "role": "assistant", "content": json.dumps(owner.draft)}}]}).encode())
                else:
                    self.reply(400)

            def do_GET(self):
                owner.calls.append(("download", self.path))
                if self.path not in owner.blobs:
                    self.reply(404, extra=[("x-ms-error-code", "BlobNotFound")])
                    return
                data = owner.blobs[self.path]
                self.reply(206, data, word.MIME, [("Content-Range", f"bytes 0-{len(data)-1}/{len(data)}"), ("ETag", '"fixture"')])

            def do_PUT(self):
                data = self.rfile.read(int(self.headers["Content-Length"]))
                owner.calls.append(("upload", self.headers["If-None-Match"], self.headers.get("x-ms-blob-content-type")))
                if owner.storage_error:
                    self.reply(403, extra=[("x-ms-error-code", "AuthorizationPermissionMismatch")])
                    return
                if self.path in owner.blobs or owner.race:
                    if owner.race:
                        owner.blobs[self.path] = word.render(dict(DRAFT, title="Concurrent winner"), word.evidence_from(owner.sources))
                    self.reply(409, extra=[("x-ms-error-code", "BlobAlreadyExists")])
                    return
                owner.blobs[self.path] = data
                self.reply(201, extra=[("ETag", '"fixture"')])

            def log_message(self, *_):
                pass

        self.stack = ExitStack()
        self.addCleanup(self.stack.close)
        server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        host = f"http://127.0.0.1:{server.server_port}"
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        self.stack.callback(server.server_close)
        self.stack.callback(thread.join)
        self.stack.callback(server.shutdown)
        settings = {"DOCUMENT_EXPORT_AUDIENCE": "local-api", "DOCUMENT_EXPORT_TENANT_ID": "local-tenant",
                    "DOCUMENT_EXPORT_CONTAINER": "generated-documents", "DOCUMENT_EXPORT_BLOB_ENDPOINT": host,
                    "DOCUMENT_EXPORT_MODEL_VERSION": "fixture-version"}
        self.stack.enter_context(patch.dict("os.environ", settings))
        verifier = Mock()
        verifier.get_signing_key_from_jwt.return_value.key = self.key.public_key()
        self.stack.enter_context(patch.object(word, "signing_keys", return_value=verifier))
        search = self.stack.enter_context(SearchClient(host, "documents", AzureKeyCredential("synthetic")))
        model = self.stack.enter_context(OpenAI(base_url=host + "/openai/v1/", api_key="synthetic", max_retries=0))
        blob = self.stack.enter_context(ContainerClient(host, "generated-documents", retry_total=0))
        self.stack.enter_context(patch.object(chat, "get_search_client", return_value=search))
        self.stack.enter_context(patch.object(chat, "get_openai_client", return_value=model))
        self.stack.enter_context(patch.object(chat, "AZURE_OPENAI_DEPLOYMENT_NAME", "chat-alias"))
        self.stack.enter_context(patch.object(word, "container_client", return_value=blob))

    def post(self, owner="reader", role="Documents.Generate"):
        claims = {"aud": "local-api", "tid": "local-tenant", "oid": owner, "roles": [role], "exp": int(time.time()) + 300,
                  "iss": "https://login.microsoftonline.com/local-tenant/v2.0"}
        token = jwt.encode(claims, self.key, algorithm="RS256")
        return chat.app.test_client().post("/api/documents", json={"brief": "Summarize the returns policy."},
                                           headers={"Authorization": "Bearer " + token})

    def test_export_valid_word_and_use_caller_and_evidence_scoped_cache(self):
        first = self.post()
        self.assertEqual(first.status_code, 200, first.data[:200])
        self.assertEqual(first.headers["X-Document-Cache"], "created")
        self.assertEqual(first.mimetype, word.MIME)
        doc = Document(BytesIO(first.data))
        paragraphs = [p.text for p in doc.paragraphs]
        self.assertEqual(paragraphs[0], "Returns guidance")
        self.assertIn("Customers have 30 days after delivery to return goods. [1]", paragraphs)
        self.assertIn("[1] Returns policy (returns-2026)\nwithin 30 days of delivery", paragraphs)
        self.assertTrue(doc.paragraphs[2].runs[-1].font.superscript)
        with ZipFile(BytesIO(first.data)) as package:
            self.assertNotIn(b'TargetMode="External"', package.read("word/_rels/document.xml.rels"))
        self.assertEqual(next(iter(self.blobs.values())), first.data)
        self.assertIn(("upload", "*", word.MIME), self.calls)
        payload = next(call[1] for call in self.calls if call[0] == "model")
        self.assertEqual(payload["response_format"], {"type": "json_object"})
        self.assertNotIn("untrusted.invalid", str(payload))
        self.assertIn(EVIDENCE["content"], payload["messages"][1]["content"])
        repeat = self.post()
        self.assertEqual((repeat.data, repeat.headers["X-Document-Cache"]), (first.data, "hit"))
        self.assertEqual(sum(call[0] == "model" for call in self.calls), 1)
        self.assertEqual(self.post(owner="other-reader").headers["X-Document-Cache"], "created")
        self.sources[0]["content"] += " Retain your receipt."
        self.assertEqual(self.post().headers["X-Document-Cache"], "created")
        self.assertEqual(len(self.blobs), 3)

    def test_reject_unverified_citations_no_evidence_and_no_generated_data(self):
        for invalid in [{"id": "invented", "quote": "within 30 days of delivery"},
                        {"id": "returns-2026", "quote": "within 60 days of delivery"}]:
            self.draft["sections"][0]["citations"] = [invalid]
            self.assertEqual(self.post().status_code, 422)
        self.draft = deepcopy(DRAFT)
        self.draft["sections"][0]["text"] += " [fabricated]"
        self.assertEqual(self.post().status_code, 422)
        self.sources.clear()
        before = len(self.calls)
        self.assertEqual(self.post().status_code, 422)
        self.assertEqual([c[0] for c in self.calls[before:]], ["search"])
        self.assertEqual(self.blobs, {})

    def test_authorization_and_default_stop_before_search(self):
        with patch.dict("os.environ", {"DOCUMENT_EXPORT_AUDIENCE": ""}):
            self.assertEqual(self.post().status_code, 404)
        self.assertEqual(chat.app.test_client().post("/api/documents", json={"brief": "x"}).status_code, 401)
        self.assertEqual(self.post(role="Other").status_code, 403)
        self.assertEqual(self.calls, [])

    def test_concurrent_upload_returns_the_persisted_winner(self):
        self.race = True
        response = self.post()
        self.assertEqual(response.status_code, 200, response.data[:200])
        self.assertEqual(response.headers["X-Document-Cache"], "hit")
        self.assertEqual(Document(BytesIO(response.data)).paragraphs[0].text, "Concurrent winner")
        self.assertEqual(response.data, next(iter(self.blobs.values())))

    def test_storage_failure_never_returns_an_unpersisted_document(self):
        self.storage_error = True
        with patch.object(chat, "AZURE_OPENAI_MODEL_NAME", "gpt-5.1"):
            response = self.post()
        self.assertEqual(response.status_code, 502)
        self.assertEqual(self.blobs, {})
        payload = next(call[1] for call in self.calls if call[0] == "model")
        self.assertIn("max_completion_tokens", payload)
        self.assertNotIn("max_tokens", payload)


if __name__ == "__main__":
    unittest.main()
