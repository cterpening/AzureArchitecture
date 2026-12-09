import importlib.util
from pathlib import Path
import unittest
from unittest.mock import Mock

from azure.core.credentials import AccessToken

module = Path(__file__).resolve().parents[1] / "external_chat.py"
spec = importlib.util.spec_from_file_location("external_chat", module)
external_chat = importlib.util.module_from_spec(spec)
spec.loader.exec_module(external_chat)


class ExternalChatTests(unittest.TestCase):
    def setUp(self):
        self.http = Mock()
        self.identity = Mock()
        self.identity.get_token.return_value = AccessToken("local-test-token", 0)
        self.host = "https://gateway.example.test"

    def test_requests_gateway_scope_and_submits_bearer_only(self):
        result = self.http.post.return_value
        result.status_code = 200
        result.json.return_value = {"choices": [{"message": {"content": "Hello"}}]}
        self.assertEqual(external_chat.chat(self.host + "/", "api-id", "Hi", self.identity, self.http), "Hello")
        self.identity.get_token.assert_called_once_with("api://api-id/.default")
        self.http.post.assert_called_once_with(
            self.host + "/openai-entra/deployments/gpt-4o/chat/completions",
            params={"api-version": "2024-10-21"}, headers={"Authorization": "Bearer local-test-token"},
            json={"messages": [{"role": "user", "content": "Hi"}]},
            allow_redirects=False, timeout=(5, 60))
        result.raise_for_status.assert_called_once()

    def test_rejects_unsafe_origin_before_requesting_token(self):
        for url in ["http://gateway.example.test", self.host + "/operation", "https://user@gateway.example.test"]:
            with self.subTest(url=url), self.assertRaises(ValueError):
                external_chat.chat(url, "api-id", "Hi", self.identity, self.http)
        self.identity.get_token.assert_not_called()
        self.http.post.assert_not_called()

    def test_refuses_redirect(self):
        self.http.post.return_value.status_code = 307
        with self.assertRaises(RuntimeError):
            external_chat.chat(self.host, "api-id", "Hi", self.identity, self.http)
        self.assertEqual(self.http.post.call_count, 1)
