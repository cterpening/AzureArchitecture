import json
from io import BytesIO
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import sys
import threading
import unittest
from urllib.parse import urlsplit
from uuid import uuid4

from pypdf import PdfReader

from azure.core.credentials import AzureKeyCredential
from azure.search.documents import SearchClient
from azure.search.documents.indexes import SearchIndexClient
from azure.search.documents.knowledgebases import KnowledgeBaseRetrievalClient
from azure.storage.blob import BlobServiceClient, ContentSettings

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import images
import sample


CFG = {"source_storage_id": "/subscriptions/test/resourceGroups/g/providers/Microsoft.Storage/storageAccounts/source",
       "asset_storage_id": "/subscriptions/test/resourceGroups/g/providers/Microsoft.Storage/storageAccounts/assets",
       "asset_endpoint": "https://assets.blob.core.windows.net/", "foundry_endpoint": "https://sample.services.ai.azure.com"}
DOC = "https://source.blob.core.windows.net/documents/service-handoff.pdf"
REF = "11.7:handoff/figure.png"
STATUS = {"kind": "azureBlob", "synchronizationStatus": "active",
          "lastSynchronizationState": {"endTime": "2026-12-09T14:00:00Z", "itemsUpdatesProcessed": 1, "itemsUpdatesFailed": 0}}


class Service(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, code, obj):
        value = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(value)))
        self.end_headers()
        self.wfile.write(value)

    def do_GET(self):
        path = urlsplit(self.path).path
        if "status" in path:
            return self.reply(200, self.server.status)
        obj = self.server.objects.get("source" if "knowledgesources" in path else "base")
        self.reply(200, obj) if obj else self.reply(404, {"error": {"message": path}})

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        path = urlsplit(self.path).path
        self.server.events.append((self.path, body))
        if path.endswith("/knowledgesources") or path.endswith("/knowledgebases"):
            key = "source" if "knowledgesources" in path else "base"
            if key in self.server.objects:
                return self.reply(409, {"error": {"message": "already exists"}})
            if key == "source":
                body["azureBlobParameters"]["createdResources"] = {"index": "generated-manuals", "indexer": "generated-indexer"}
            self.server.objects[key] = body
            return self.reply(201, body)
        if path.endswith("/retrieve"):
            served = body["knowledgeSourceParams"][0]["enableImageServing"]
            return self.reply(200, {"response": [{"role": "assistant", "content": [{"type": "text", "text": "A blue box leads to orange [ref_id:0]."}]}],
                                    "activity": [{"type": "azureBlob", "id": 0, "imageServing": {
                                        "imagesRetrieved": int(served), "imagesSentToModel": int(served), "verbalizationUsed": True}}],
                                    "references": [{"type": "azureBlob", "id": "0", "activitySource": 0, "blobUrl": DOC}]})
        if "search" in path and "docs" in path:
            return self.reply(200, {"value": [{"blob_url": "uncited.pdf", "image_path": ["other.jpg"]},
                                            {"blob_url": DOC, "image_path": [self.server.image_ref], "snippet": "handoff"}]})
        self.reply(404, {"error": {"message": path}})


class Images(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), Service)
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()
        cls.addClassCleanup(cls.server.server_close)
        cls.addClassCleanup(cls.server.shutdown)
        url = f"http://127.0.0.1:{cls.server.server_port}"
        key = AzureKeyCredential("loopback-only")
        cls.admin = SearchIndexClient(url, key, api_version=images.API)
        cls.retrieval = KnowledgeBaseRetrievalClient(url, key, knowledge_base_name=images.BASE, api_version=images.API)
        cls.search = SearchClient(url, "generated-manuals", key, api_version=images.API)
        for client in (cls.admin, cls.retrieval, cls.search):
            cls.addClassCleanup(client.close)

    def setUp(self):
        self.server.objects, self.server.events = {}, []
        self.server.status, self.server.image_ref = STATUS, REF

    def test_managed_indexer_skillset_and_projection_contract(self):
        args = (self.admin, CFG, "chat", "gpt-5.1", "embeddings")
        resources = images.prepare(*args)
        self.assertEqual(resources["index"], "generated-manuals")
        path, source = self.server.events[0]
        self.assertIn("api-version=" + images.API, path)
        params = source["azureBlobParameters"]
        self.assertEqual((params["connectionString"], params["containerName"]), ("ResourceId=" + CFG["source_storage_id"], "documents"))
        ingestion = params["ingestionParameters"]
        self.assertEqual(ingestion["assetStore"], {"connectionString": "ResourceId=" + CFG["asset_storage_id"], "containerName": "image-assets"})
        self.assertEqual(ingestion["contentExtractionMode"], "standard")
        self.assertFalse(ingestion["disableImageVerbalization"])
        self.assertEqual(ingestion["aiServices"]["uri"], CFG["foundry_endpoint"])
        self.assertEqual(ingestion["embeddingModel"]["azureOpenAIParameters"]["modelName"], "text-embedding-3-large")
        self.assertTrue(self.server.objects["base"]["knowledgeSources"][0]["enableImageServing"])
        self.assertEqual(images.prepare(*args), resources)
        self.server.objects["source"]["azureBlobParameters"]["containerName"] = "another-team"
        with self.assertRaisesRegex(ValueError, "different definition"):
            images.prepare(*args)

    def test_disable_and_enable_image_serving(self):
        for include in (False, True):
            result = images.retrieve(self.retrieval, "Which box receives the arrow?", include)
            path, body = self.server.events[-1]
            self.assertEqual((body["outputMode"], body["includeActivity"]), ("answerSynthesis", True))
            self.assertEqual(body["knowledgeSourceParams"][0]["enableImageServing"], include)
            self.assertEqual(result["image_activity"][0]["imagesSentToModel"], int(include))
            self.assertEqual(result["citations"], [{"id": "0", "blob_url": DOC}])
            self.assertIn("[ref_id:0]", result["answer"])

    def test_ingestion_wait_and_failure(self):
        self.assertEqual(images.wait_for_ingestion(self.admin, timeout=0)["itemsUpdatesProcessed"], 1)
        self.server.status = {"kind": "azureBlob", "currentSynchronizationState": {"itemsUpdatesFailed": 1}}
        with self.assertRaisesRegex(RuntimeError, "failures"):
            images.wait_for_ingestion(self.admin, timeout=0)
        self.server.status = {"kind": "azureBlob", "synchronizationStatus": "active"}
        with self.assertRaises(TimeoutError):
            images.wait_for_ingestion(self.admin, timeout=0)

    def test_validate_projected_references(self):
        host = CFG["asset_endpoint"]
        self.assertEqual(images.blob_name(REF, host), "handoff/figure.png")
        self.assertEqual(images.blob_name(host + "image-assets/a%20b.png", host), "a b.png")
        for path in ("https://other.invalid/image-assets/x.png", host + "documents/x.png", "/x.png", "11.7:../x.png",
                     host + "image-assets/%2e%2e/x.png", host + "image-assets/x.png?sig=y", "http://elsewhere/x", "//other/x"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                images.blob_name(path, host)
        with self.assertRaises(LookupError):
            images.cited_image(self.search, None, CFG, "handoff", [])

    @unittest.skipUnless(os.getenv("IMAGE_TEST_STORAGE"), "Set IMAGE_TEST_STORAGE to a local Azurite Blob connection.")
    def test_cited_projection_download_from_azurite(self):
        with BlobServiceClient.from_connection_string(os.environ["IMAGE_TEST_STORAGE"]) as storage:
            self.assertIn(urlsplit(storage.url).hostname, ("127.0.0.1", "localhost", "::1"))
            container = storage.create_container("images" + uuid4().hex)
            source = storage.create_container("source" + uuid4().hex)
            try:
                raw = source.get_blob_client("service-handoff.pdf")
                raw.upload_blob(sample.sample_pdf(), content_settings=ContentSettings(content_type="application/pdf"))
                page = PdfReader(BytesIO(raw.download_blob().readall())).pages[0]
                self.assertIn("Service handoff", page.extract_text())
                figure = page.images[0]
                self.assertEqual((figure.name, figure.image.size), ("Fig.png", (100, 40)))
                self.assertEqual(figure.image.getpixel((10, 15)), (34, 95, 180))
                self.assertEqual(figure.image.getpixel((75, 15)), (220, 110, 25))
                png = bytes(figure.data)
                blob = container.get_blob_client("handoff/figure.png")
                blob.upload_blob(png, content_settings=ContentSettings(content_type="image/png"))
                answer = images.retrieve(self.retrieval, "Which box receives the arrow?", True)
                origin, name, content = images.cited_image(self.search, container, CFG, "handoff", answer["citations"])
                self.assertEqual((origin, name, content), (DOC, "handoff/figure.png", png))
                blob.upload_blob(b"wrong content", overwrite=True, content_settings=ContentSettings(content_type="image/png"))
                with self.assertRaisesRegex(ValueError, "PNG or JPEG"):
                    images.cited_image(self.search, container, CFG, "handoff", answer["citations"])
            finally:
                source.delete_container()
                container.delete_container()
