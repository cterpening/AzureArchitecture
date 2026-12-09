import importlib.util
import io
import json
import os
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from threading import Event
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit

import requests
from azure.batch import models


script = Path(__file__).resolve().parents[1] / "simple-batch-job.py"
spec = importlib.util.spec_from_file_location("simple_batch_job", script)
example = importlib.util.module_from_spec(spec)
spec.loader.exec_module(example)


def reply(request, status, body):
    response = requests.Response()
    response.status_code = status
    response._content = body
    response._content_consumed = True
    response.raw = io.BytesIO(body)
    response.request, response.url = request, request.url
    response.headers["Content-Type"] = "application/json"
    return response


class BatchJobs(unittest.TestCase):
    def setUp(self):
        self.environment = patch.dict(os.environ, {
            "BATCH_ACCOUNT_NAME": "example", "BATCH_ACCOUNT_KEY": "YQ==",
            "BATCH_ACCOUNT_URL": "https://example.invalid",
        }, clear=True)
        self.environment.start()
        self.addCleanup(self.environment.stop)
        self.stdout, self.stderr = io.StringIO(), io.StringIO()
        for context in (redirect_stdout(self.stdout), redirect_stderr(self.stderr)):
            context.__enter__()
            self.addCleanup(context.__exit__, None, None, None)
        self.manager = example.BatchJobManager("example", "YQ==", "https://example.invalid")

    def test_real_sdk_submits_tasks_then_enables_termination_and_reads_output(self):
        observed = []
        deletion_checked = Event()
        task = {"id": "task-0000", "state": "completed", "executionInfo": {
            "result": "success", "exitCode": 0, "retryCount": 0, "requeueCount": 0}}

        def send(session, request, **kwargs):
            method, path = request.method, urlsplit(request.url).path
            observed.append((method, path))
            self.assertEqual(parse_qs(urlsplit(request.url).query)["api-version"], ["2026-10-01"])
            payload = json.loads(request.body) if request.body else None
            if (method, path) == ("POST", "/jobs"):
                self.assertEqual(payload["poolInfo"], {"poolId": "pool-a"})
                self.assertEqual(payload["onAllTasksComplete"], "noaction")
                status, body = 201, b""
            elif (method, path) == ("POST", "/jobs/test/addtaskcollection"):
                self.assertEqual(payload["value"][0]["id"], task["id"])
                status, body = 200, json.dumps({"value": [{"taskId": task["id"], "status": "success"}]}).encode()
            elif (method, path) == ("PATCH", "/jobs/test"):
                self.assertEqual(payload, {"onAllTasksComplete": "terminatejob"})
                status, body = 200, b""
            elif (method, path) == ("GET", "/jobs/test/tasks"):
                status, body = 200, json.dumps({"value": [task]}).encode()
            elif path.endswith("/files/stdout.txt") and method == "GET":
                self.assertEqual(request.headers["ocp-range"], "bytes=0-799")
                status, body = 200, b"example stdout"
            elif (method, path) == ("DELETE", "/jobs/test"):
                status, body = 202, b""
            elif (method, path) == ("GET", "/jobs/test"):
                status, body = 404, b'{"code":"JobNotFound","message":{"value":"Deleted"}}'
                deletion_checked.set()
            else:
                self.fail(f"Unexpected request {method} {path}")
            return reply(request, status, body)

        with patch("requests.Session.send", autospec=True, side_effect=send):
            result = example.main(["--job-id", "test", "--pool-id", "pool-a",
                                   "--task-count", "1", "--cleanup"])
            self.assertTrue(deletion_checked.wait(5), self.stderr.getvalue())
        self.assertEqual(result, 0, self.stderr.getvalue())
        self.assertEqual([method for method, _ in observed],
                         ["POST", "POST", "PATCH", "GET", "GET", "GET", "DELETE", "GET"])
        self.assertIn("example stdout", self.stdout.getvalue())

    def test_streamed_multibyte_output_is_decoded_across_chunks(self):
        task = models.BatchTask(id="one", state=models.BatchTaskState.COMPLETED)
        with patch.object(self.manager.batch_client, "list_tasks", return_value=[task]), \
             patch.object(self.manager.batch_client, "download_task_file",
                          return_value=iter([b"\xc3", b"\xa9" + b"a" * 300])):
            self.manager.get_task_results("job")
        self.assertIn("Output: \u00e9" + "a" * 199 + "\n", self.stdout.getvalue())

    def test_monitor_reports_failed_task_or_missing_execution_result(self):
        for info in ({"result": "failure", "exitCode": 0}, {"exitCode": 7},
                     {"failureInfo": {"category": "UserError", "message": "download failed"}}, {}):
            with self.subTest(info=info):
                task = models.BatchTask({"id": "failed-task", "state": "completed",
                                                     "executionInfo": info})
                with patch.object(self.manager.batch_client, "list_tasks", return_value=[task]):
                    self.assertFalse(self.manager.monitor_tasks("job"))
        self.assertIn("failed-task", self.stderr.getvalue())

    def test_empty_or_running_job_times_out_and_cleanup_preserves_it(self):
        for tasks in ([], [models.BatchTask(id="one", state="running")]):
            with self.subTest(tasks=tasks), patch.object(self.manager.batch_client, "list_tasks", return_value=tasks):
                self.assertFalse(self.manager.monitor_tasks("job", 0))
        self.assertIn("Timed out", self.stderr.getvalue())
        with patch.object(example, "BatchJobManager", autospec=True) as factory:
            manager = factory.return_value
            manager.batch_client = self.manager.batch_client
            manager.monitor_tasks.return_value = False
            with patch.object(manager.batch_client, "update_job"):
                result = example.main(["--job-id", "test", "--pool-id", "pool", "--cleanup"])
            manager.cleanup_job.assert_not_called()
            self.assertEqual(result, 1)

    def test_rejects_arm_pool_id_before_any_request(self):
        with patch.object(self.manager.batch_client, "create_job") as add, self.assertRaisesRegex(ValueError, "pool name"):
            self.manager.create_job("job", "/subscriptions/example/resourceGroups/rg")
        add.assert_not_called()

    def test_retries_only_reuse_active_jobs_on_the_requested_pool(self):
        for state, pool, reusable in [("active", "POOL-A", True), ("active", "other", False),
                                      ("completed", "pool-a", False)]:
            def send(session, request, **kwargs):
                if request.method == "POST":
                    return reply(request, 409, b'{"code":"JobExists","message":{"value":"Already exists"}}')
                self.assertEqual((request.method, urlsplit(request.url).path), ("GET", "/jobs/test"))
                existing = {"id": "test", "state": state, "poolInfo": {"poolId": pool}}
                return reply(request, 200, json.dumps(existing).encode())

            with self.subTest(state=state, pool=pool), patch("requests.Session.send", autospec=True, side_effect=send):
                if reusable:
                    self.manager.create_job("test", "pool-a")
                else:
                    with self.assertRaisesRegex(ValueError, "not active on pool"):
                        self.manager.create_job("test", "pool-a")

    def test_collection_error_does_not_enable_termination_or_cleanup(self):
        calls = []

        def send(session, request, **kwargs):
            path = urlsplit(request.url).path
            calls.append((request.method, path))
            if path == "/jobs":
                return reply(request, 201, b"")
            self.assertEqual((request.method, path), ("POST", "/jobs/test/addtaskcollection"))
            result = {"value": [{"taskId": "task-0000", "status": "clienterror",
                                 "error": {"code": "InvalidPropertyValue", "message": {"value": "Invalid task"}}}]}
            return reply(request, 200, json.dumps(result).encode())

        with patch("requests.Session.send", autospec=True, side_effect=send):
            result = example.main(["--job-id", "test", "--pool-id", "pool-a", "--task-count", "1", "--cleanup"])
        self.assertEqual(result, 1)
        self.assertEqual(calls, [("POST", "/jobs"), ("POST", "/jobs/test/addtaskcollection")])

    def test_blob_helpers_send_signed_urls_for_existing_private_storage(self):
        manager = example.BatchJobManager("example", "YQ==", "https://example.invalid", "storage", "YQ==")
        with patch.object(manager.batch_client, "create_task", autospec=True) as add:
            manager.add_task_with_resource_files("job", "input-task", "cmd", ["file.txt"])
            resource = add.call_args.args[1].resource_files[0]
            manager.add_task_with_output_files("job", "output-task", "cmd")
            output = add.call_args.args[1].output_files[0].destination.container
        for url, path, permission in [(resource.http_url, "/input/file.txt", "r"),
                                      (output.container_url, "/output", "w")]:
            parts = urlsplit(url)
            query = parse_qs(parts.query)
            self.assertEqual(parts.path, path)
            self.assertEqual(query["sp"], [permission])
            self.assertTrue(query["sig"][0])
