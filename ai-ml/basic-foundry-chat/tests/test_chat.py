"""Exercise the browser, real Foundry SDK and Responses server using local service fixtures."""
from contextlib import ExitStack
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import sys
from threading import Thread
import time
import unittest
from unittest.mock import Mock, patch

from azure.ai.agentserver.responses import InMemoryResponseProvider
from azure.ai.projects import AIProjectClient
from azure.core.credentials import AccessToken, AzureKeyCredential
from azure.search.documents import SearchClient
import httpx2
from starlette.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from agent.agent import build_host
from release import definition, select_release
from ui.app import create_app


class LocalIdentity:
    def get_token(self, *scopes, **kwargs):
        if "https://ai.azure.com/.default" not in scopes:
            raise AssertionError(scopes)
        return AccessToken("local-test", int(time.time()) + 3600)


class FixtureSearch(BaseHTTPRequestHandler):
    def do_POST(self):
        payload = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        self.server.queries.append((self.path, payload))
        rows = [] if payload["search"] == "no match" else [
            {"id": "desk", "title": "Demo desk", "content": "The help desk opens at 09:00 UTC."}]
        data = json.dumps({"value": rows}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


class ChatTests(unittest.TestCase):
    def setUp(self):
        stack = self.enterContext(ExitStack())
        stack.enter_context(patch.dict(os.environ, {"AZURE_AI_MODEL_DEPLOYMENT_NAME": "chat-model",
                                                    "OTEL_SDK_DISABLED": "true"}))
        server = ThreadingHTTPServer(("127.0.0.1", 0), FixtureSearch)
        self.searches = server.queries = []
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        stack.callback(server.server_close)
        stack.callback(server.shutdown)
        search = SearchClient(f"http://127.0.0.1:{server.server_port}", "documents", AzureKeyCredential("local"))
        stack.callback(search.close)

        self.requests = []
        self.conversations = {}
        self.fail_model = False
        project = AIProjectClient("https://example.services.ai.azure.com/api/projects/chat", LocalIdentity(),
                                  allow_preview=True)
        stack.callback(project.close)
        def sdk(agent=None):
            return stack.enter_context(project.get_openai_client(
                agent_name=agent, max_retries=0, http_client=httpx2.Client(transport=httpx2.MockTransport(self.dispatch))))
        model = sdk()
        self.host = stack.enter_context(TestClient(build_host(lambda: (search, model), InMemoryResponseProvider())))
        remote = sdk("grounded-chat")
        self.browser = create_app(lambda: remote).test_client()

    def dispatch(self, request):
        self.assertEqual(request.headers.get("Authorization"), "Bearer local-test")
        path = request.url.path
        body = json.loads(request.content)
        self.requests.append((path, body))
        if path.endswith("/agents/grounded-chat/endpoint/protocols/openai/conversations"):
            conversation = "conv_" + str(len(self.conversations) + 1)
            self.conversations[conversation] = None
            return httpx2.Response(200, json={"id": conversation, "object": "conversation", "created_at": 1})
        if path.endswith("/agents/grounded-chat/endpoint/protocols/openai/responses"):
            # The local hosting SDK exposes /responses. Emulate the service's conversation routing using its prior response.
            conversation = body["conversation"]
            turn = {"input": body["input"]}
            if previous := self.conversations[conversation]:
                turn["previous_response_id"] = previous
            result = self.host.post("/responses", json=turn)
            if result.status_code == 200:
                self.conversations[conversation] = result.json()["id"]
            return httpx2.Response(result.status_code, json=result.json())
        self.assertRegex(path, r"/api/projects/chat/openai/(v1/)?responses$")
        if self.fail_model:
            return httpx2.Response(503, json={"error": {"message": "fixture failure"}})
        self.assertEqual(body["model"], "chat-model")
        evidence = json.loads(body["input"][-1]["content"])
        self.assertEqual(evidence["passages"][0]["title"], "Demo desk")
        return httpx2.Response(200, json={"id": "resp_model", "object": "response", "status": "completed",
            "output": [{"id": "msg_model", "type": "message", "role": "assistant", "status": "completed",
                        "content": [{"type": "output_text", "text": "09:00 UTC <example>", "annotations": []}]}]})

    def visit(self, owner):
        result = self.browser.get("/", headers={"X-MS-CLIENT-PRINCIPAL-ID": owner}, base_url="https://example.test")
        self.assertEqual(result.status_code, 200)
        return re.search(r'name="csrf" value="([^"]+)"', result.get_data(as_text=True))[1]

    def post(self, owner, csrf, **form):
        return self.browser.post("/", headers={"X-MS-CLIENT-PRINCIPAL-ID": owner}, base_url="https://example.test",
                                 data={"csrf": csrf, **form})

    def test_grounded_turns_use_real_sdk_and_preserve_history(self):
        self.assertEqual(self.host.get("/readiness").status_code, 200)
        csrf = self.visit("caller-a")
        result = self.post("caller-a", csrf, question="When does the desk open?")
        self.assertEqual(result.status_code, 200, result.get_data(as_text=True))
        self.assertIn("09:00 UTC &lt;example&gt;", result.get_data(as_text=True))
        self.assertIn("Retrieved sources\n- Demo desk", result.get_data(as_text=True))
        self.assertEqual(self.searches[0][1]["top"], 3)
        self.assertIn("documents", self.searches[0][0])
        self.assertEqual(self.post("caller-a", csrf, question="And when is that in UTC?").status_code, 200)
        messages = self.requests[-1][1]["input"]
        self.assertTrue(any(x["role"] == "assistant" and "09:00" in x["content"] for x in messages[:-1]))
        self.assertEqual(len(self.conversations), 1)

    def test_identity_change_and_reset_create_distinct_conversations(self):
        token_a = self.visit("a")
        self.assertEqual(self.post("a", token_a, question="desk").status_code, 200)
        token_b = self.visit("b")
        self.assertNotEqual(token_a, token_b)
        self.assertEqual(self.post("b", token_a, question="desk").status_code, 403)
        self.assertEqual(self.post("b", token_b, question="desk", conversation="conv_1").status_code, 200)
        self.assertEqual(len(self.conversations), 2)
        self.post("b", token_b, action="reset")
        self.assertEqual(self.post("b", token_b, question="desk").status_code, 200)
        self.assertEqual(len(self.conversations), 3)

    def test_no_search_result_skips_model(self):
        result = self.post("a", self.visit("a"), question="no match")
        self.assertIn("No indexed passage", result.get_data(as_text=True))
        self.assertEqual(len(self.requests), 2)

    def test_input_and_anonymous_request_rejected(self):
        self.assertEqual(self.browser.get("/").status_code, 401)
        self.assertEqual(self.post("a", self.visit("a"), question=" ").status_code, 400)
        self.assertFalse(self.requests)

    def test_upstream_failure_returns_error(self):
        self.fail_model = True
        result = self.post("a", self.visit("a"), question="desk")
        self.assertEqual(result.status_code, 502)
        self.assertNotIn("fixture failure", result.get_data(as_text=True))


class ReleaseTests(unittest.TestCase):
    def test_retried_registration_reuses_matching_version(self):
        image = "demoacr.azurecr.io/chat-agent@sha256:" + "a" * 64
        config = definition(image, "https://demo.search.windows.net")
        agents = Mock()
        agents.list_versions.return_value = []
        select_release(agents, config)
        created = agents.create_version.return_value
        created.metadata = agents.create_version.call_args.kwargs["metadata"]
        agents.list_versions.return_value = [created]
        self.assertIs(select_release(agents, config), created)
        agents.create_version.assert_called_once()

    def test_pinned_image_and_responses_protocol(self):
        endpoint = "https://demo-knowledge.search.windows.net"
        image = "demoacr.azurecr.io/chat-agent@sha256:" + "a" * 64
        data = definition(image, endpoint).as_dict()
        self.assertEqual(data["kind"], "hosted")
        self.assertEqual(data["protocol_versions"], [{"protocol": "responses", "version": "2.0.0"}])
        self.assertEqual(data["container_configuration"]["image"], image)
        self.assertEqual(data["environment_variables"]["SEARCH_ENDPOINT"], endpoint)
        with self.assertRaises(ValueError):
            definition("demoacr.azurecr.io/chat-agent:latest", endpoint)
