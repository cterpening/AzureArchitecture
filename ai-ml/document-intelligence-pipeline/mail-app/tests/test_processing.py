"""Test the Function binding, real PDF splitting and Document Intelligence SDK over loopback."""
from concurrent.futures import ThreadPoolExecutor
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO
import json
import os
import threading
import unittest
from uuid import uuid4

from azure.ai.documentintelligence import DocumentIntelligenceClient
from azure.core.credentials import AzureKeyCredential
from azure.core.exceptions import HttpResponseError, ResourceExistsError
from azure.cosmos.exceptions import CosmosResourceExistsError
from azure.storage.blob import BlobServiceClient
from pypdf import PdfReader, PdfWriter

from function_app import app
from processing import MAX_INPUT_BYTES, invoice_index, process


def pdf_bytes(count):
    output = BytesIO()
    writer = PdfWriter()
    for page in range(count):
        writer.add_blank_page(width=300 + page, height=400)
    writer.write(output)
    return output.getvalue()


class Service:
    def __init__(self):
        self.documents = []
        self.barrier = None
        self.fail_once = False
        state = self

        class Handler(BaseHTTPRequestHandler):
            def reply(self, status, body, **headers):
                payload = json.dumps(body).encode()
                self.send_response(status)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(payload)))
                for name, value in headers.items():
                    self.send_header(name, value)
                self.end_headers()
                self.wfile.write(payload)

            def do_POST(self):
                assert self.headers["Content-Type"] == "application/octet-stream"
                assert self.path.startswith("/documentintelligence/documentModels/prebuilt-invoice:analyze?")
                raw = self.rfile.read(int(self.headers["Content-Length"]))
                parsed = PdfReader(BytesIO(raw))
                assert len(parsed.pages) == 1
                state.documents.append(int(parsed.pages[0].mediabox.width))
                if state.barrier:
                    state.barrier.wait(timeout=10)
                if state.fail_once:
                    state.fail_once = False
                    self.reply(400, {"error": {"code": "InvalidContent", "message": "fixture"}})
                    return
                result_id = str(uuid4())
                path = state.endpoint + "/documentintelligence/documentModels/prebuilt-invoice/analyzeResults/" + result_id
                self.reply(202, {}, **{"Operation-Location": path + "?api-version=2024-11-30", "Retry-After": "0"})

            def do_GET(self):
                assert "/analyzeResults/" in self.path
                label = self.path.split("/")[-1].split("?")[0]
                result = {"apiVersion": "2024-11-30", "stringIndexType": "textElements",
                          "modelId": "prebuilt-invoice", "content": label, "pages": [],
                          "documents": [{"docType": "invoice", "fields": {
                              "InvoiceId": {"type": "string", "content": label, "confidence": 0.98}
                          }}]}
                self.reply(200, {"status": "succeeded", "createdDateTime": "2026-01-01T00:00:00Z",
                                 "lastUpdatedDateTime": "2026-01-01T00:00:01Z", "analyzeResult": result})

            def log_message(self, *_):
                pass

        self.server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.endpoint = f"http://127.0.0.1:{self.server.server_port}"
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        self.client = DocumentIntelligenceClient(self.endpoint, AzureKeyCredential("loopback"),
                                                 polling_interval=0, retry_total=0)

    def close(self):
        self.client.close()
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()


class Index:
    def __init__(self):
        self.items = {}
        self.fail_once = False
        self.lock = threading.Lock()

    def create_item(self, item):
        if self.fail_once:
            self.fail_once = False
            raise RuntimeError("Cosmos fixture unavailable")
        with self.lock:
            key = (item["documentId"], item["id"])
            if key in self.items:
                raise CosmosResourceExistsError(status_code=409)
            self.items[key] = item

    def read_item(self, key, partition_key):
        return self.items[partition_key, key]


class ValidationTests(unittest.TestCase):
    def test_trigger_contract(self):
        function, = app.get_functions()
        trigger, = function.get_bindings()
        binding = trigger.get_dict_repr()
        self.assertEqual(binding["path"], "pdf-inbox/{name}")
        self.assertEqual(binding["connection"], "AzureWebJobsStorage")

    def test_rejected_inputs(self):
        for data in (b"not a PDF", b"x" * (MAX_INPUT_BYTES + 1), pdf_bytes(0), pdf_bytes(21)):
            with self.subTest(size=len(data)), self.assertRaises(ValueError):
                process(BytesIO(data), None, None, None, "fixture")
        writer = PdfWriter()
        writer.add_blank_page(100, 100)
        writer.encrypt("example")
        output = BytesIO()
        writer.write(output)
        with self.assertRaisesRegex(ValueError, "unencrypted"):
            process(BytesIO(output.getvalue()), None, None, None, "fixture")

    def test_index_bounds(self):
        result = {"modelId": "custom", "documents": [{"docType": "invoice", "fields": {
            "InvoiceId": {"content": "A" * 2048}, "CustomerAddress": {"content": "private"}}}] * 9}
        item = invoice_index(result, "a", 1, 3, "a/0001.json")
        self.assertEqual(len(item["forms"]), 8)
        self.assertEqual(set(item["forms"][0]["fields"]), {"InvoiceId"})
        self.assertEqual(len(item["forms"][0]["fields"]["InvoiceId"]["text"]), 512)


@unittest.skipUnless(os.environ.get("PDF_TEST_AZURITE"), "set PDF_TEST_AZURITE to a disposable local Blob connection string")
class ProcessingTests(unittest.TestCase):
    def setUp(self):
        self.storage = BlobServiceClient.from_connection_string(os.environ["PDF_TEST_AZURITE"], api_version="2023-11-03")
        if self.storage.primary_hostname.split(":")[0] not in {"127.0.0.1", "localhost"}:
            self.fail("Use a local Azurite fixture.")
        self.addCleanup(self.storage.close)
        for name in ("pdf-pages", "pdf-results"):
            try:
                self.storage.create_container(name)
            except ResourceExistsError:
                pass
        self.service = Service()
        self.addCleanup(self.service.close)
        self.index = Index()

    def data(self, count):
        # Include a test-specific ID to isolate concurrently executing test runs.
        writer = PdfWriter()
        for page in PdfReader(BytesIO(pdf_bytes(count))).pages:
            writer.add_page(page)
        writer.add_metadata({"/TestRun": str(uuid4())})
        output = BytesIO()
        writer.write(output)
        return output.getvalue()

    def run_form(self, content):
        return process(BytesIO(content), self.storage, self.service.client, self.index, "prebuilt-invoice")

    def test_two_pages_and_repeat(self):
        data = self.data(2)
        doc = self.run_form(data)
        self.assertEqual(self.run_form(data), doc)
        self.assertEqual(self.service.documents, [300, 301])
        for i in (1, 2):
            raw = self.storage.get_blob_client("pdf-pages", f"{doc}/{i:04d}.pdf").download_blob().readall()
            self.assertEqual(int(PdfReader(BytesIO(raw)).pages[0].mediabox.width), 299 + i)
            item = self.index.items[doc, str(i)]
            result = json.loads(self.storage.get_blob_client("pdf-results", item["resultBlob"]).download_blob().readall())
            self.assertEqual(item["forms"][0]["fields"]["InvoiceId"]["text"], result["content"])

    def test_recover_after_result_before_index(self):
        data = self.data(1)
        self.index.fail_once = True
        with self.assertRaisesRegex(RuntimeError, "Cosmos fixture"):
            self.run_form(data)
        self.run_form(data)
        self.assertEqual(len(self.service.documents), 1)
        self.assertEqual(len(self.index.items), 1)

    def test_recover_after_analyzer_error(self):
        data = self.data(1)
        self.service.fail_once = True
        with self.assertRaises(HttpResponseError):
            self.run_form(data)
        self.run_form(data)
        self.assertEqual(len(self.service.documents), 2)
        self.assertEqual(len(self.index.items), 1)

    def test_overlapping_deliveries_index_stored_winner(self):
        self.service.barrier = threading.Barrier(2)
        data = self.data(1)
        with ThreadPoolExecutor(max_workers=2) as pool:
            documents = list(pool.map(self.run_form, [data, data]))
        self.assertEqual(documents[0], documents[1])
        self.assertEqual(len(self.index.items), 1)
        self.assertEqual(len(self.service.documents), 2)
        item = next(iter(self.index.items.values()))
        raw = self.storage.get_blob_client("pdf-results", item["resultBlob"]).download_blob().readall()
        self.assertEqual(item["forms"][0]["fields"]["InvoiceId"]["text"], json.loads(raw)["content"])

    def test_conflicting_index_is_reported(self):
        data = self.data(1)
        key = self.run_form(data)
        self.index.items[key, "1"]["modelId"] = "another-model"
        with self.assertRaisesRegex(ValueError, "conflicts"):
            self.run_form(data)


if __name__ == "__main__":
    unittest.main()
