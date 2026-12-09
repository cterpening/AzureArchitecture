"""Test registration request bodies, ownership and retry handling without a workspace."""
import base64
import unittest
from register import register

CONFIG = dict(mode="eventhubs", namespace="taxi-test", rides_hub="rides", fares_hub="fares",
              credential="source", zones="/vol/zones.csv", bronze="/bronze", silver="/silver",
              gold="/gold", checkpoints="/state")


class Workspace:
    def __init__(self):
        self.jobs = []
        self.notebooks = {}
        self.writes = []

    def call(self, method, path, payload=None):
        if path.endswith("mkdirs"):
            return {}
        if path.endswith("workspace/import"):
            self.notebooks[payload["path"]] = base64.b64decode(payload["content"]).decode()
        elif path.startswith("/api/2.2/jobs/list?"):
            if "page_token" not in path:
                return {"next_page_token": "second"}
            return {"jobs": self.jobs}
        elif path.endswith("/create"):
            self.writes.append("create")
            self.jobs.append({"job_id": 17, "settings": payload})
            return {"job_id": 17}
        elif path.endswith("/reset"):
            self.assert_job_id(payload)
            self.writes.append("reset")
            self.jobs[0]["settings"] = payload["new_settings"]
        else:
            raise AssertionError(path)
        return {}

    def assert_job_id(self, payload):
        if payload["job_id"] != self.jobs[0]["job_id"]:
            raise AssertionError("Updated a different workspace job")


class RegistrationTests(unittest.TestCase):
    def setUp(self):
        self.ws = Workspace()

    def release(self, config=CONFIG, code="revision1"):
        return register(self.ws.call, "taxi-release", "demo-cluster", "run-as-app", config, code)

    def test_create_retry_and_code_revision(self):
        one = self.release()
        self.assertEqual(self.release(), one)
        two = self.release(CONFIG | {"cosmos": {"endpoint": "https://example.documents.azure.com",
            "credential": "writer", "database": "taxi", "container": "trips"}}, "revision2")
        self.assertEqual(two["jobId"], one["jobId"])
        self.assertNotEqual(two["pipelineSha"], one["pipelineSha"])
        self.assertEqual(self.ws.writes, ["create", "reset", "reset"])
        self.assertEqual(set(self.ws.notebooks.values()), {"revision1", "revision2"})
        settings = self.ws.jobs[0]["settings"]
        self.assertEqual(settings["run_as"]["service_principal_name"], "run-as-app")
        task, = settings["tasks"]
        self.assertEqual(task["libraries"], [{"pypi": {"package": "azure-cosmos==4.17.1"}}])
        self.assertEqual(self.ws.notebooks[task["notebook_task"]["notebook_path"]], "revision2")

    def test_refuse_existing_unmanaged_or_ambiguous_job(self):
        self.ws.jobs = [{"job_id": 9, "settings": {"name": "taxi-release", "tags": {}}}]
        with self.assertRaises(ValueError):
            self.release()
        self.ws.jobs *= 2
        with self.assertRaises(ValueError):
            self.release()
        self.assertFalse(self.ws.writes)

    def test_reject_overlapping_paths_and_incomplete_sources(self):
        for config in (CONFIG | {"gold": "/silver/gold"}, CONFIG | {"fares_hub": ""}, CONFIG | {"fares_hub": "rides"}, CONFIG | {"cosmos": {"endpoint": "x"}}):
            with self.assertRaises(ValueError):
                self.release(config)
        self.assertFalse(self.ws.notebooks)


if __name__ == "__main__":
    unittest.main()
