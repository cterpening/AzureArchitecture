"""Exercise real QDK, Azure Quantum and Blob SDK code behind an in-memory HTTP transport."""

from io import BytesIO
import json
from urllib.parse import urlsplit
from uuid import UUID
import unittest
from unittest.mock import patch

from azure.core.credentials import AccessToken
from azure.quantum import Workspace
from requests import Response, Session
from requests.structures import CaseInsensitiveDict
from urllib3.response import HTTPResponse

import quantum_app as app


RID = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/demo/providers/Microsoft.Quantum/workspaces/demo"
REQUEST = UUID("94fc2530-38dd-40ff-8fad-eac388525bfd")
TARGETS = [{"id": "ionq", "currentAvailability": "Available",
            "targets": [{"id": app.TARGET, "currentAvailability": "Available", "averageQueueTime": 0}]}]


class LocalCredential:
    def get_token(self, *args, **kwargs):
        return AccessToken("fixture", 4102444800)


class Service:
    def __init__(self):
        self.jobs = {}
        self.inputs = {}
        self.puts = []
        self.targets = TARGETS
        self.interrupt = None
        self.refuse_read = False
        self.output = {"DataFormat": "microsoft.quantum-results.v2", "Results": [{
            "Histogram": [{"Display": "[0, 0]", "Count": 1}, {"Display": "[1, 1]", "Count": 1}],
            "Shots": [[0, 0], [1, 1]],
        }]}

    def send(self, request, **kwargs):
        parts = urlsplit(request.url)
        path = parts.path
        method = request.method
        code, payload, headers = 200, {}, {}
        if parts.netloc == "storage.blob.core.windows.net":
            if method == "PUT":
                assert path not in self.inputs, "Input blob overwrite"
                self.inputs[path] = request.body
                code = 201
            elif method == "GET" and path.endswith("/output"):
                payload = json.dumps(self.output).encode()
                headers["Content-Range"] = f"bytes 0-{len(payload)-1}/{len(payload)}"
                headers["x-ms-blob-type"] = "BlockBlob"
                headers["ETag"] = '"test"'
            else:
                raise AssertionError((method, path))
        elif parts.netloc != "eastus.quantum.azure.com":
            raise AssertionError((method, parts.netloc, path))
        elif path.endswith("/providerStatus") and method == "GET":
            payload = {"value": self.targets}
        elif path.endswith("/storage/sasUri") and method == "POST":
            body = json.loads(request.body)
            url = "https://storage.blob.core.windows.net/" + body["containerName"]
            if body.get("blobName"):
                url += "/" + body["blobName"]
            payload = {"sasUri": url + "?sig=fixture&se=2100-01-01T00%3A00%3A00Z"}
        elif "/jobs/" in path:
            job_id = path.rsplit("/", 1)[1]
            if method == "GET":
                if self.refuse_read:
                    code = 403
                elif job_id in self.jobs:
                    payload = self.jobs[job_id]
                else:
                    code = 404
            elif method == "PUT":
                self.puts.append(job_id)
                body = json.loads(request.body)
                outcome = self.interrupt
                self.interrupt = None
                if outcome != "before":
                    payload = self.jobs.setdefault(job_id, {**body, "id": job_id, "status": "Waiting",
                        "outputDataUri": f"https://storage.blob.core.windows.net/job-{job_id}/output"})
                code = 409 if outcome else 200
            else:
                raise AssertionError((method, path))
        else:
            raise AssertionError((method, path))
        if code >= 400:
            payload = {"error": {"code": str(code), "message": "fixture error"}}
        body = payload if isinstance(payload, bytes) else json.dumps(payload).encode()
        reply = Response()
        reply.status_code = code
        reply.request = request
        reply.url = request.url
        reply.headers = CaseInsensitiveDict({"Content-Type": "application/json", "Content-Length": str(len(body)), **headers})
        reply.raw = HTTPResponse(body=BytesIO(body), headers=reply.headers, preload_content=False)
        return reply


class WorkflowTests(unittest.TestCase):
    def setUp(self):
        self.service = Service()
        service = self.service
        transport = patch.object(Session, "send", lambda _, request, **kw: service.send(request, **kw))
        transport.start()
        self.addCleanup(transport.stop)
        self.workspace = Workspace(resource_id=RID, location="eastus", credential=LocalCredential(),
                                   _quantum_endpoint="https://eastus.quantum.azure.com", _workspace_kind="V1")
        self.job_id, self.metadata = app.submission(RID, REQUEST, "even", 2)

    def submit(self):
        return app.submit(self.workspace, self.job_id, self.metadata)

    def test_local_measurements_and_uploaded_base_profile_for_both_parities(self):
        for parity in ("even", "odd"):
            with self.subTest(parity=parity):
                self.assertEqual(app.simulate(parity, 40)["parity_probability"], 1)
                job_id, metadata = app.submission(RID, REQUEST, parity, 2)
                app.submit(self.workspace, job_id, metadata)
                path = urlsplit(self.service.jobs[job_id]["inputDataUri"]).path
                uploaded = self.service.inputs[path]
                self.assertIn(b'"qir_profiles"="base_profile"', uploaded)
                self.assertIn(b"ENTRYPOINT__main", uploaded)
                self.assertEqual(b"call void @__quantum__qis__x__body(" in uploaded, parity == "odd")
        for count in (0, 1001):
            with self.assertRaises(ValueError):
                app.simulate("even", count)

    def test_submit_status_and_real_sdk_result_decoder(self):
        self.submit()
        job = self.service.jobs[self.job_id]
        self.assertEqual((job["inputDataFormat"], job["outputDataFormat"], job["target"]),
                         ("qir.v1", "microsoft.quantum-results.v2", app.TARGET))
        self.assertEqual(job["inputParams"]["shots"], 2)
        self.assertNotIn("?", job["inputDataUri"])
        for state in app.ACTIVE:
            job["status"] = state
            self.assertEqual(app.read(self.workspace, self.job_id, "status", 0)["status"], state)
            with self.assertRaisesRegex(app.WorkflowError, "Resume"):
                app.read(self.workspace, self.job_id, "wait", 0)
        for state in app.SUCCESS:
            job["status"] = state
            result = app.read(self.workspace, self.job_id, "result", 0)
            self.assertEqual(result["probabilities"]["11"], 0.5)
            self.assertEqual(result["parity_probability"], 1)

    def test_recovers_after_upload_before_or_after_acceptance(self):
        self.service.interrupt = "before"
        with self.assertRaisesRegex(app.WorkflowError, "Retry"):
            self.submit()
        self.service.interrupt = "after"
        self.assertEqual(self.submit().id, self.job_id)
        self.assertEqual(self.submit().id, self.job_id)
        self.assertEqual(self.service.puts, [self.job_id] * 2)
        self.assertEqual(len(self.service.jobs), 1)
        self.assertEqual(len(self.service.inputs), 2)
        self.assertEqual(len(set(self.service.inputs.values())), 1)

    def test_different_inputs_and_foreign_jobs(self):
        for parity, shots in [("odd", 2), ("even", 3)]:
            self.assertNotEqual(app.submission(RID, REQUEST, parity, shots)[0], self.job_id)
        self.submit()
        self.service.jobs[self.job_id]["metadata"]["parity"] = "odd"
        with self.assertRaisesRegex(app.WorkflowError, "identity"):
            self.submit()
        self.service.jobs[self.job_id]["target"] = "another-target"
        with self.assertRaisesRegex(app.WorkflowError, "identity"):
            app.read(self.workspace, self.job_id, "result", 0)

    def test_wait_can_resume_an_existing_job(self):
        self.submit()
        with patch.object(app.time, "sleep", side_effect=lambda _: self.service.jobs[self.job_id].update(status="Completed")):
            result = app.read(self.workspace, self.job_id, "wait", 30)
        self.assertEqual(result["parity_probability"], 1)
        self.assertEqual(self.service.puts, [self.job_id])

    def test_provider_missing_or_lookup_denied(self):
        self.service.targets = []
        with self.assertRaisesRegex(app.WorkflowError, "unavailable"):
            self.submit()
        self.service.refuse_read = True
        with self.assertRaises(app.HttpResponseError):
            self.submit()
        self.assertEqual(self.service.puts, [])

    def test_failed_cancelled_and_damaged_results(self):
        self.submit()
        for status in ("Failed", "Cancelled"):
            self.service.jobs[self.job_id]["status"] = status
            with self.assertRaisesRegex(app.WorkflowError, status):
                app.read(self.workspace, self.job_id, "result", 0)
        self.service.jobs[self.job_id]["status"] = "Succeeded"
        self.service.output["Results"][0]["Histogram"][0]["Display"] = "[2, 0]"
        with self.assertRaisesRegex(app.WorkflowError, "outcome"):
            app.read(self.workspace, self.job_id, "result", 0)


if __name__ == "__main__":
    unittest.main()
