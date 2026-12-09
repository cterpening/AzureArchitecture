import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import urllib.error
from io import BytesIO
from unittest.mock import patch
import yaml

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from workflow import API, ARTIFACTS, review, smoke


class WorkflowTests(unittest.TestCase):
    def setUp(self):
        self.scratch = tempfile.TemporaryDirectory()
        self.addCleanup(self.scratch.cleanup)
        self.tmp = Path(self.scratch.name)
        self.trace = self.tmp / "requests.jsonl"
        self.trace.touch()

    def run_cli(self, service, *args):
        env = dict(os.environ, APIM_TRACE=str(self.trace), APIM_GROUP="rg-test", APIM_SERVICE=service,
                   APIM_SUBSCRIPTION="00000000-0000-4000-8000-000000000001",
                   NODE_OPTIONS=f'--import="{(ROOT / "tests/arm-fixture.mjs").as_uri()}"')
        p = subprocess.run([sys.executable, str(ROOT / "workflow.py"), *args], capture_output=True,
                           text=True, env=env, timeout=45)
        self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
        requests = [json.loads(line) for line in self.trace.read_text().splitlines()]
        self.trace.write_text("")
        return requests

    def test_real_extractor_imports_only_the_selected_api(self):
        directory = self.tmp / "extracted"
        requests = self.run_cli("source", "extract", "--directory", str(directory))
        self.assertTrue(requests)
        self.assertEqual({request["method"] for request in requests}, {"GET"})
        review(directory)
        self.assertEqual([p.name for p in (directory / "apis").iterdir()], ["release-check"])
        published = self.run_cli("test", "publish", "--target", "test", "--directory", str(directory))
        imported = next(req["body"] for req in published if req["method"] == "PUT" and req["path"] == "apis/release-check")
        self.assertIn("get-status", imported["properties"]["value"])
        self.assertNotIn("id", imported)

    def test_real_cli_previews_then_publishes_the_same_api_to_each_target(self):
        for target in ("test", "production"):
            with self.subTest(target=target):
                requests = self.run_cli(target, "preview", "--target", target)
                self.assertTrue(all(req["method"] == "GET" for req in requests))
                requests = self.run_cli(target, "publish", "--target", target)
                writes = [req for req in requests if req["method"] != "GET"]
                self.assertEqual({req["path"] for req in writes}, {"apis/release-check", "apis/release-check/policies/policy"})
                self.assertEqual({req["service"] for req in writes}, {target})
                api = next(req["body"]["properties"] for req in writes if req["path"] == "apis/release-check")
                self.assertEqual(api["displayName"], f"Release check - {target}")
                self.assertTrue(api["subscriptionRequired"])
                self.assertIn("get-status", api["value"])
                policy = next(req["body"]["properties"] for req in writes if req["path"].endswith("/policy"))
                self.assertIn('{"status":"ready"}', policy["value"])

    def test_review_rejects_anonymous_breaking_and_unowned_artifacts(self):
        directory = self.tmp / "candidate"
        shutil.copytree(ARTIFACTS, directory)
        for path, old, new in (("apiInformation.json", "true", "false"),
                               ("specification.yaml", "get-status", "other"),
                               ("policy.xml", "ready", "unavailable")):
            file = directory / API / path
            original = file.read_text()
            file.write_text(original.replace(old, new))
            with self.subTest(path=path), self.assertRaises(ValueError):
                review(directory)
            file.write_text(original)
        (directory / "extra.json").write_text("{}")
        with self.assertRaises(ValueError):
            review(directory)

    def test_target_reconciliation_checks_the_override(self):
        directory = self.tmp / "reconciled"
        shutil.copytree(ARTIFACTS, directory)
        with self.assertRaisesRegex(ValueError, "display name"):
            review(directory, "test")
        info = directory / API / "apiInformation.json"
        metadata = json.loads(info.read_text())
        metadata["properties"]["displayName"] = "Release check - test"
        info.write_text(json.dumps(metadata))
        review(directory, "test")
        with self.assertRaisesRegex(ValueError, "display name"):
            review(directory, "production")

    def test_gateway_probe_requires_authentication_and_checks_the_response(self):
        with patch.dict(os.environ, APIM_SERVICE="synthetic", APIM_TEST_KEY="offline-probe"), \
                patch("urllib.request.build_opener") as create:
            opener = create.return_value
            positive = BytesIO(b'{"status":"ready"}')
            positive.status = 200
            opener.open.side_effect = [urllib.error.HTTPError("fixture", 401, "Unauthorized", {}, None), positive]
            smoke()
            requests = [call.args[0] for call in opener.open.call_args_list]
            self.assertEqual(requests[0], "https://synthetic.azure-api.net/release-check/status")
            self.assertEqual(requests[1].get_header("Ocp-apim-subscription-key"), "offline-probe")
            opener.open.side_effect = [BytesIO(b'{}')]
            with self.assertRaisesRegex(ValueError, "unauthenticated"):
                smoke()

    def test_promotion_gates_both_targets_on_preview_and_test_success(self):
        promotion = yaml.safe_load((ROOT / "promote-pipeline.yml").read_text())
        self.assertEqual(promotion["lockBehavior"], "sequential")
        stages = [stage["parameters"] for stage in promotion["stages"]]
        self.assertEqual([s["target"] for s in stages], ["test", "production"])
        self.assertEqual(stages[1]["dependsOn"], [stages[0]["stage"]])
        self.assertNotEqual(stages[0]["connection"], stages[1]["connection"])
        preview, publish = yaml.safe_load((ROOT / "release-stage.yml").read_text())["stages"]
        self.assertEqual(publish["dependsOn"], preview["stage"])
        self.assertIn("'Succeeded'", publish["condition"])
        self.assertIn("refs/heads/main", publish["condition"])
        commands = yaml.safe_load((ROOT / "command.yml").read_text())["steps"][0]["inputs"]["inlineScript"]
        self.assertLess(commands.index("workflow.py preview"), commands.index("workflow.py publish"))
        self.assertLess(commands.index("workflow.py publish"), commands.index("workflow.py smoke"))


if __name__ == "__main__":
    unittest.main()
