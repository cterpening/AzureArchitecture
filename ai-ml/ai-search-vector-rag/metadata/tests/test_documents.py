import base64
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import sys
import threading
import unittest
from unittest.mock import patch
from urllib.parse import urlsplit
from uuid import uuid4

from azure.core.credentials import AzureKeyCredential
from azure.data.tables import TableServiceClient
from azure.search.documents import SearchClient
from azure.search.documents.indexes import SearchIndexClient, SearchIndexerClient
from azure.storage.blob import BlobServiceClient


sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import documents as app


def path_key(uri):
    encoded = base64.urlsafe_b64encode(uri.encode()).decode()
    stripped = encoded.rstrip("=")
    return stripped + str(len(encoded) - len(stripped))


class SearchService(BaseHTTPRequestHandler):
    """Loopback fixture for the subset of the REST indexing contract used in this example."""
    def log_message(self, *args):
        pass

    def reply(self, status, value):
        raw = json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self):
        path = urlsplit(self.path).path
        match = re.search(r"/(indexes|datasources|indexers)(?:\('([^']+)'\)|/([^/]+))", path)
        if not match:
            return self.reply(404, {})
        key = match[2] or match[3]
        if path.endswith(("/status", "/search.status")):
            return self.reply(200, {"name": key, "status": "running", "lastResult": self.server.runs.get(key),
                                    "executionHistory": [], "limits": {}})
        value = self.server.definitions.get(key)
        self.reply(200, value) if value else self.reply(404, {"error": {"code": "NotFound", "message": key}})

    def do_POST(self):
        path = urlsplit(self.path).path
        body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", "0"))) or "{}")
        self.server.events.append((self.path, body))
        if any(path.endswith("/" + kind) for kind in ("indexes", "datasources", "indexers")):
            self.server.definitions[body["name"]] = body
            return self.reply(201, body)
        if path.endswith("/run") or path.endswith("/search.run"):
            name = next(key for key in (app.BLOB_INDEXER, app.TABLE_INDEXER) if key in path)
            if self.server.stale:
                return self.reply(202, {})
            if self.server.joined:
                self.server.runs[name].update(status="success", itemsFailed=0)
                return self.reply(409, {"error": {"message": "already running"}})
            indexer = self.server.definitions[name]
            inputs = self.server.inputs[name]
            for row in inputs:
                mapped = {}
                for field in indexer["fieldMappings"]:
                    val = row[field["sourceFieldName"]]
                    if field.get("mappingFunction", {}).get("name") == "base64Encode":
                        val = path_key(val)
                    mapped[field["targetFieldName"]] = val
                self.server.docs.setdefault(mapped["id"], {}).update(mapped)
            seq = self.server.counter
            self.server.counter += 1
            self.server.runs[name] = {"startTime": f"2026-12-09T14:00:{seq:02d}Z", "status": self.server.run_status,
                                      "itemsProcessed": len(inputs), "itemsFailed": int(self.server.run_status != "success"), "errors": []}
            return self.reply(202, {})
        if "docs" in path and "search" in path:
            values = []
            for row in self.server.docs.values():
                if not all(row.get(k) for k in ("sourceUrl", "businessImpact", "documentType")):
                    continue
                if any(row[field] != val.replace("''", "'") for field, val in
                       re.findall(r"(businessImpact|documentType) eq '((?:''|[^'])*)'", body["filter"])):
                    continue
                fields = ("content", "filename", "author", "documentType", "businessImpact")
                if body["search"] != "*" and not any(body["search"].lower() in row[field].lower() for field in fields):
                    continue
                values.append(row)
            return self.reply(200, {"value": values})
        self.reply(404, {"error": {"code": "UnsupportedTestRoute", "message": path}})


class Metadata(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), SearchService)
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()
        cls.addClassCleanup(cls.server.server_close)
        cls.addClassCleanup(cls.server.shutdown)
        url = f"http://127.0.0.1:{cls.server.server_port}"
        key = AzureKeyCredential("local-test-key")
        cls.indexes = SearchIndexClient(url, key, api_version=app.API)
        cls.indexers = SearchIndexerClient(url, key, api_version=app.API)
        cls.search = SearchClient(url, app.INDEX, key, api_version=app.API)
        for client in (cls.indexes, cls.indexers, cls.search):
            cls.addClassCleanup(client.close)

    def setUp(self):
        srv = self.server
        srv.definitions, srv.runs, srv.events, srv.docs = {}, {}, [], {}
        srv.run_status, srv.counter, srv.stale, srv.joined = "success", 1, False, False
        srv.inputs = {app.BLOB_INDEXER: [], app.TABLE_INDEXER: []}

    def test_install_real_sdk_and_replay(self):
        args = (self.indexes, self.indexers, "/subscriptions/test/storageAccounts/corpus")
        app.install(*args)
        defs = self.server.definitions
        self.assertEqual(len(defs), 5)
        file, table = defs[app.BLOB_INDEXER], defs[app.TABLE_INDEXER]
        self.assertEqual(file["targetIndexName"], table["targetIndexName"])
        self.assertEqual(file["fieldMappings"][0]["mappingFunction"], table["fieldMappings"][0]["mappingFunction"])
        self.assertEqual(file["fieldMappings"][0]["mappingFunction"]["parameters"], {"useHttpServerUtilityUrlTokenEncode": True})
        self.assertEqual((file["fieldMappings"][0]["sourceFieldName"], table["fieldMappings"][0]["sourceFieldName"]),
                         ("metadata_storage_path", "BlobUri"))
        self.assertEqual(defs[table["dataSourceName"]]["type"], "azuretable")
        self.assertEqual(defs[table["dataSourceName"]]["container"]["name"], app.TABLE)
        self.assertTrue(all(("api-version=" + app.API) in path for path, _ in self.server.events))
        app.install(*args)
        self.assertEqual(len(self.server.events), 5)
        defs[app.INDEX]["description"] = "unrelated"
        with self.assertRaisesRegex(ValueError, "different definition"):
            app.install(*args)

    def test_completeness_filters_and_reserved_characters(self):
        self.assertEqual(app.query(self.search, "*", "https://corp.blob.core.windows.net", doc_type="Editor's memo"), [])
        _, payload = self.server.events[-1]
        self.assertIn("documentType eq 'Editor''s memo'", payload["filter"])
        self.assertIn("sourceUrl ne null", payload["filter"])
        self.assertIn("businessImpact ne null", payload["filter"])
        with self.assertRaises(ValueError):
            app.query(self.search, " ", "https://corp.blob.core.windows.net")

    def test_previous_success_does_not_mask_pending_run(self):
        app.install(self.indexes, self.indexers, "/subscriptions/test/storageAccounts/corpus")
        app.run_indexer(self.indexers, app.BLOB_INDEXER, timeout=0)
        self.server.stale = True
        with self.assertRaises(TimeoutError):
            app.run_indexer(self.indexers, app.BLOB_INDEXER, timeout=0)
        self.server.stale, self.server.joined = False, True
        self.server.runs[app.BLOB_INDEXER]["status"] = "inProgress"
        self.assertEqual(app.run_indexer(self.indexers, app.BLOB_INDEXER, timeout=0), 0)

    def test_failed_indexer(self):
        app.install(self.indexes, self.indexers, "/subscriptions/test/storageAccounts/corpus")
        self.server.run_status = "transientFailure"
        with self.assertRaisesRegex(RuntimeError, "failed"):
            app.run_indexer(self.indexers, app.BLOB_INDEXER, timeout=0)

    @unittest.skipUnless(os.getenv("METADATA_TEST_STORAGE"), "Set METADATA_TEST_STORAGE for local Blob and Table emulators.")
    def test_azurite_two_source_join_and_metadata_updates(self):
        conn = os.environ["METADATA_TEST_STORAGE"]
        with BlobServiceClient.from_connection_string(conn) as blob_service, TableServiceClient.from_connection_string(conn) as table_service:
            for host in (blob_service.url, table_service.url):
                self.assertIn(urlsplit(host).hostname, ("localhost", "127.0.0.1", "::1"))
            with patch.object(app, "BLOBS", "meta" + uuid4().hex), patch.object(app, "TABLE", "Meta" + uuid4().hex):
                container = blob_service.create_container(app.BLOBS)
                table = table_service.create_table(app.TABLE)
                try:
                    app.seed(container, table)
                    app.seed(container, table)
                    rows = list(table.list_entities())
                    self.assertEqual(len(rows), 2)
                    self.server.inputs[app.TABLE_INDEXER] = rows
                    for obj in container.list_blobs(include=["metadata"]):
                        blob = container.get_blob_client(obj.name)
                        self.server.inputs[app.BLOB_INDEXER].append({"metadata_storage_path": blob.url, "metadata_storage_name": obj.name,
                                                                  "author": obj.metadata["author"], "content": blob.download_blob().readall().decode()})
                    app.install(self.indexes, self.indexers, "/subscriptions/test/storageAccounts/corpus")
                    self.assertEqual(app.run_indexer(self.indexers, app.TABLE_INDEXER, timeout=0), 2)
                    self.assertEqual(app.query(self.search, "harbor", blob_service.url, impact="high"), [])
                    self.assertEqual(app.run_indexer(self.indexers, app.BLOB_INDEXER, timeout=0), 2)
                    self.assertEqual(len(self.server.docs), 2)
                    hits = app.query(self.search, "harbor", blob_service.url, impact="high", doc_type="Report")
                    self.assertEqual([(h["file"], h["author"]) for h in hits], [("handoff.txt", "Taylor")])
                    self.assertTrue(hits[0]["source"].endswith("/handoff.txt"))
                    self.assertIn("orange channel", hits[0]["excerpt"])
                    row = next(r for r in rows if r["Impact"] == "high")
                    row["Impact"] = "medium"
                    table.update_entity(row)
                    self.server.inputs[app.TABLE_INDEXER] = list(table.list_entities())
                    app.run_indexer(self.indexers, app.TABLE_INDEXER, timeout=0)
                    self.assertEqual(app.query(self.search, "harbor", blob_service.url, impact="high"), [])
                    self.assertEqual(app.query(self.search, "Taylor", blob_service.url, impact="medium")[0]["file"], "handoff.txt")
                    self.assertEqual(len(self.server.docs), 2)
                    with self.assertRaisesRegex(ValueError, "Conflicting metadata"):
                        app.seed(container, table)
                finally:
                    table_service.delete_table(app.TABLE)
                    container.delete_container()
