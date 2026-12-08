from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import app as chat


class ChatTests(unittest.TestCase):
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
