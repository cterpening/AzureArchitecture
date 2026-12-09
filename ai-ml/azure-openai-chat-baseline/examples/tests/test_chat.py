from pathlib import Path
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import sys
from threading import Thread
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import app as chat


class ChatTests(unittest.TestCase):
    def test_sdk_sends_authenticated_chat_to_v1_and_explicit_dated_endpoint(self):
        received = []

        class Handler(BaseHTTPRequestHandler):
            def do_POST(self):
                data = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
                received.append((self.path, self.headers["Authorization"], data))
                answer = {"id": "local", "object": "chat.completion", "created": 1,
                          "model": data["model"], "choices": [{"index": 0, "finish_reason": "stop",
                          "message": {"role": "assistant", "content": "ok"}}]}
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.end_headers()
                self.wfile.write(json.dumps(answer).encode())

            def log_message(self, *args):
                pass

        with HTTPServer(("127.0.0.1", 0), Handler) as server:
            worker = Thread(target=server.serve_forever, daemon=True)
            worker.start()
            try:
                for version, expected in [("v1", "/openai/v1/chat/completions"),
                        ("2024-10-21", "/openai/deployments/example/chat/completions?api-version=2024-10-21")]:
                    with self.subTest(version=version), patch.object(chat, "AZURE_OPENAI_API_VERSION", version), \
                            patch.object(chat, "AZURE_OPENAI_ENDPOINT", f"http://127.0.0.1:{server.server_port}/"), \
                            patch.object(chat, "get_bearer_token_provider", return_value=lambda: "local-fixture"):
                        chat.get_openai_client.cache_clear()
                        with chat.get_openai_client() as client:
                            result = client.chat.completions.create(model="example",
                                      messages=[{"role": "user", "content": "test"}])
                        self.assertEqual(result.choices[0].message.content, "ok")
                        self.assertEqual(received[-1][:2], (expected, "Bearer local-fixture"))
                        self.assertEqual(received[-1][2]["model"], "example")
                # Exercise the real Flask route, retrieval prompt and Azure SDK without inference charges.
                with patch.object(chat, "AZURE_OPENAI_ENDPOINT", f"http://127.0.0.1:{server.server_port}"), \
                        patch.object(chat, "AZURE_OPENAI_API_VERSION", "v1"), \
                        patch.object(chat, "get_bearer_token_provider", return_value=lambda: "local-fixture"), \
                        patch.object(chat, "AZURE_OPENAI_DEPLOYMENT_NAME", "chat-canary"), \
                        patch.object(chat, "get_search_client") as search, patch.object(chat, "get_database") as db:
                    db.return_value.get_container_client.return_value.query_items.return_value = []
                    search.return_value.search.return_value = [
                        {"id": "policy", "title": "Returns", "content": "Returns are accepted for 30 days.",
                         "url": "https://example.org/returns"}]
                    chat.get_openai_client.cache_clear()
                    try:
                        for family in ("gpt-4o", "gpt-5.1"):
                            with self.subTest(family=family), patch.object(chat, "AZURE_OPENAI_MODEL_NAME", family):
                                result = chat.app.test_client().post("/api/chat", json={
                                    "message": "How long do I have to return my order?", "session_id": "test"})
                                self.assertEqual(result.status_code, 200)
                                self.assertEqual(result.json["sources"][0]["title"], "Returns")
                                path, auth, payload = received[-1]
                                self.assertEqual((path, auth, payload["model"]),
                                                 ("/openai/v1/chat/completions", "Bearer local-fixture", "chat-canary"))
                                self.assertIn("30 days", payload["messages"][0]["content"])
                                if family == "gpt-5.1":
                                    self.assertEqual(payload["max_completion_tokens"], 1000)
                                    self.assertNotIn("temperature", payload)
                                    self.assertNotIn("max_tokens", payload)
                                else:
                                    self.assertEqual(payload["temperature"], 0.7)
                                    self.assertEqual(payload["max_tokens"], 1000)
                    finally:
                        chat.get_openai_client().close()
            finally:
                chat.get_openai_client.cache_clear()
                server.shutdown()
                worker.join()

    def test_health_and_invalid_request_without_cloud(self):
        client = chat.app.test_client()
        self.assertEqual(client.get("/health").status_code, 200)
        self.assertEqual(client.get("/").status_code, 200)
        for data in ([], {}, {"message": 23}, {"message": " "}):
            self.assertEqual(client.post("/api/chat", json=data).status_code, 400)

    @patch.object(chat, "get_database")
    def test_history_scoped_to_user_and_partition_in_chronological_order(self, database):
        query = database.return_value.get_container_client.return_value.query_items
        newest = {"role": "assistant", "content": "answer"}
        oldest = {"role": "user", "content": "question"}
        query.return_value = [newest, oldest]
        history = chat.get_conversation_history("session-a", "user-a")
        self.assertEqual(history, [oldest, newest])
        args = query.call_args.kwargs
        self.assertEqual(args["partition_key"], "session-a")
        self.assertEqual({p["value"] for p in args["parameters"]},
                         {"session-a", "user-a", chat.MAX_CONVERSATION_HISTORY})
        self.assertIn("c.userId = @user", args["query"])

    @patch.object(chat, "get_database")
    @patch.object(chat, "get_search_client")
    @patch.object(chat, "get_openai_client")
    def test_chat_saves_messages_and_returns_sources(self, model, search, database):
        search.return_value.search.return_value = [{"title": "Example", "content": "info", "url": "https://example.org"}]
        model.return_value.chat.completions.create.return_value.choices[0].message.content = "Answer"
        response = chat.app.test_client().post("/api/chat", json={"message": "Question", "user_id": "reader"})
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json["message"], "Answer")
        self.assertEqual(response.json["sources"][0]["title"], "Example")
        saved = [call.args[0] for call in database.return_value.get_container_client.return_value.create_item.call_args_list]
        self.assertEqual([r["role"] for r in saved if "role" in r], ["user", "assistant"])
        self.assertTrue(all(r["userId"] == "reader" for r in saved))
