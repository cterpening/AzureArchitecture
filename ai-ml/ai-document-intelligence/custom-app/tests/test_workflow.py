from hashlib import sha256
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO
import json
import os
from pathlib import Path
import sys
import threading
import unittest
from urllib.parse import urlsplit
from uuid import uuid4

from azure.ai.documentintelligence import DocumentIntelligenceAdministrationClient, DocumentIntelligenceClient
from azure.core.credentials import AzureKeyCredential
from azure.core.exceptions import HttpResponseError
from azure.storage.blob import BlobServiceClient
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import forms
import function_app
import workflow as w


def layout(values):
    words = [{"content": v, "polygon": [365, y, 490, y, 490, y + 36, 365, y + 36]} for v, y in zip(values, (185, 285))]
    return {"modelId": "prebuilt-layout", "apiVersion": w.API, "content": " ".join(values),
            "pages": [{"pageNumber": 1, "width": 900, "height": 500, "unit": "pixel", "words": words}]}


class Endpoint(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, code, data, operation=None):
        raw = json.dumps(data).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        if operation:
            self.send_header("Operation-Location", f"http://127.0.0.1:{self.server.server_port}{operation}?api-version={w.API}")
            self.send_header("Retry-After", "0")
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self):
        path = urlsplit(self.path).path
        if path in self.server.operations:
            op = self.server.operations[path]
            op["polls"] += 1
            if op["polls"] == 1:
                return self.reply(200, {"status": "running"})
            return self.reply(200, op["result"])
        model_id = path.split("/")[-1]
        if model_id in self.server.models:
            return self.reply(200, self.server.models[model_id])
        self.reply(404, {"error": {"code": "NotFound", "message": "model not found"}})

    def do_POST(self):
        path = urlsplit(self.path).path
        raw = self.rfile.read(int(self.headers["Content-Length"]))
        op_id = str(uuid4())
        if path.endswith("/documentModels:build"):
            request = json.loads(raw)
            self.server.build_requests.append(request)
            model_id = request["modelId"]
            op = "/documentintelligence/operations/" + op_id
            if self.server.fail_build:
                result = {"operationId": op_id, "status": "failed", "kind": "documentModelBuild",
                          "error": {"code": "InvalidTrainingContent", "message": "fixture failure"}}
            else:
                model = {"modelId": model_id, "tags": request["tags"], "apiVersion": w.API,
                         "createdDateTime": "2026-12-09T12:00:00Z"}
                self.server.models[model_id] = model
                result = {"operationId": op_id, "status": "succeeded", "kind": "documentModelBuild", "result": model}
        elif path.endswith(":analyze"):
            model_id = path.split("/")[-1].split(":")[0]
            values = self.server.samples[sha256(raw).hexdigest()]
            self.server.analyses.append((model_id, values))
            op = path.split(":")[0] + "/analyzeResults/" + op_id
            if model_id == "prebuilt-layout":
                extracted = layout(values)
            else:
                fields = {key: {"type": "string", "valueString": val, "confidence": .98} for key, val in zip(forms.FIELDS, values)}
                if self.server.bad_holdout:
                    fields["Ticket"]["valueString"] = "wrong"
                extracted = {"modelId": model_id, "apiVersion": w.API, "content": " ".join(values),
                             "documents": [{"docType": model_id, "fields": fields}]}
            result = {"status": "succeeded", "analyzeResult": extracted}
        else:
            return self.reply(404, {})
        self.server.operations[op] = {"polls": 0, "result": result}
        self.reply(202, {}, op)


class Model(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), Endpoint)
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()
        cls.server.samples = {sha256(forms.render(*v)).hexdigest(): v for v in forms.TRAIN + forms.HOLDOUT}
        cls.addClassCleanup(cls.server.server_close)
        cls.addClassCleanup(cls.server.shutdown)
        addr = f"http://127.0.0.1:{cls.server.server_port}"
        cls.admin = DocumentIntelligenceAdministrationClient(addr, AzureKeyCredential("local-test"), polling_interval=0)
        cls.client = DocumentIntelligenceClient(addr, AzureKeyCredential("local-test"), polling_interval=0)
        cls.addClassCleanup(cls.admin.close)
        cls.addClassCleanup(cls.client.close)

    def setUp(self):
        srv = self.server
        srv.build_requests, srv.analyses, srv.models, srv.operations = [], [], {}, {}
        srv.fail_build, srv.bad_holdout = False, False

    def containers(self):
        conn = os.getenv("MODEL_TEST_STORAGE")
        if not conn:
            self.skipTest("Set MODEL_TEST_STORAGE to use the local Azurite Blob emulator.")
        blobs = BlobServiceClient.from_connection_string(conn)
        self.addCleanup(blobs.close)
        self.assertIn(urlsplit(blobs.url).hostname, ("127.0.0.1", "localhost", "::1"))
        # scan resolves well-known container names; isolate their physical storage per test.
        physical = {key: blobs.create_container("form" + uuid4().hex) for key in (w.TRAINING, w.RELEASES, "results", "documents")}
        for container in physical.values():
            self.addCleanup(container.delete_container)
        return type("Corpus", (), {"get_container_client": lambda self, key: physical[key]})()

    def test_labels_geometry_and_holdout_separation(self):
        self.assertFalse(set(forms.TRAIN) & set(forms.HOLDOUT))
        form = Image.open(BytesIO(forms.render(*forms.TRAIN[0])))
        self.assertLess(form.crop((365, 185, 490, 221)).convert("L").getextrema()[0], 100)
        page = layout(forms.TRAIN[0])
        data = w.labels("form.png", forms.TRAIN[0], page)
        self.assertEqual([x["label"] for x in data["labels"]], list(forms.FIELDS))
        self.assertTrue(all(0 <= n <= 1 for n in data["labels"][0]["value"][0]["boundingBoxes"][0]))
        page["pages"][0]["words"].append(page["pages"][0]["words"][0])
        with self.assertRaisesRegex(ValueError, "one word"):
            w.labels("form.png", forms.TRAIN[0], page)

    def test_reject_unknown_ids_and_uncertain_fields(self):
        with self.assertRaises(ValueError):
            w.checked_id("latest")
        with self.assertRaisesRegex(ValueError, "confidence"):
            w.extracted({"documents": [{"fields": {"Ticket": {"valueString": "RQ1", "confidence": .50}}}]})
        self.assertEqual(function_app.app.get_functions()[0].get_function_name(), "extract_transfers")

    def test_sdk_long_running_analysis(self):
        values = forms.HOLDOUT[0]
        self.assertEqual(w.extracted(w.analyze(self.client, "warehouse-v1", forms.render(*values))), dict(zip(forms.FIELDS, values)))
        self.assertTrue(all(v["polls"] >= 2 for v in self.server.operations.values()))

    def test_build_evaluate_publish_and_timer_replay(self):
        corpus = self.containers()
        training, releases = [corpus.get_container_client(n) for n in (w.TRAINING, w.RELEASES)]
        args = self.admin, self.client, training, releases, "warehouse-v1"
        record = w.publish(*args)
        self.assertEqual(record["evaluated"], 2)
        build = self.server.build_requests[0]
        self.assertEqual(build["modelId"], "warehouse-v1")
        self.assertEqual(build["buildMode"], "template")
        self.assertFalse(build["allowOverwrite"])
        self.assertEqual(build["azureBlobSource"]["containerUrl"], training.url)
        prefix = build["azureBlobSource"]["prefix"]
        names = [x.name[len(prefix):] for x in training.list_blobs(name_starts_with=prefix)]
        self.assertEqual(len(names), 16)
        self.assertIn("transfer-5.png.labels.json", names)
        self.assertEqual([v for m, v in self.server.analyses if m == "prebuilt-layout"], forms.TRAIN)
        self.assertEqual([v for m, v in self.server.analyses if m == "warehouse-v1"], forms.HOLDOUT)
        self.assertEqual(w.publish(*args), record)
        self.assertEqual((len(self.server.build_requests), len(self.server.analyses)), (1, 7))
        src = corpus.get_container_client("documents").get_blob_client("incoming.png")
        src.upload_blob(forms.render(*forms.HOLDOUT[1]))
        self.assertEqual(w.scan(self.admin, self.client, corpus, "warehouse-v1"), 1)
        self.assertEqual(w.scan(self.admin, self.client, corpus, "warehouse-v1"), 0)
        results = corpus.get_container_client("results")
        saved = json.loads(results.download_blob(next(iter(results.list_blobs())).name).readall())
        self.assertEqual(saved["fields"], {"Ticket": "RQ902", "Destination": "Reno"})
        src.upload_blob(forms.render(*forms.HOLDOUT[0]), overwrite=True)
        self.assertEqual(w.scan(self.admin, self.client, corpus, "warehouse-v1"), 1)
        self.assertEqual(len(list(results.list_blobs())), 2)
        self.server.models["warehouse-v1"]["tags"] = {"trainingSha256": "replaced"}
        with self.assertRaisesRegex(ValueError, "currently served"):
            w.scan(self.admin, self.client, corpus, "warehouse-v1")

    def test_failed_build_and_evaluation_cannot_publish(self):
        corpus = self.containers()
        training, releases = [corpus.get_container_client(n) for n in (w.TRAINING, w.RELEASES)]
        args = self.admin, self.client, training, releases, "warehouse-v1"
        self.server.fail_build = True
        with self.assertRaises(HttpResponseError):
            w.publish(*args)
        self.assertEqual(list(releases.list_blobs()), [])
        self.server.fail_build, self.server.bad_holdout = False, True
        with self.assertRaisesRegex(ValueError, "Held-out"):
            w.publish(*args)
        self.assertEqual(list(releases.list_blobs()), [])
        self.server.models["warehouse-v1"]["tags"] = {"trainingSha256": "different"}
        with self.assertRaisesRegex(ValueError, "different training"):
            w.publish(*args)
