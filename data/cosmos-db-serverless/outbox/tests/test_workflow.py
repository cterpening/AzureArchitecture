import base64
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import sys
import unittest
from unittest.mock import Mock
from uuid import uuid4

from azure.cosmos import CosmosClient, PartitionKey
from azure.cosmos.exceptions import CosmosResourceNotFoundError

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "app"))
from workflow import Conflict, EVENT_TTL, commit, event_for, project, relay


class Contracts(unittest.TestCase):
    def test_invalid_commands_never_write(self):
        container = Mock()
        for args in [("a/b", 0, "Name"), ("ok", False, "Name"), ("ok", -1, "Name"), ("ok", 1, " "),
                     ("ok", 1, "x" * 121)]:
            with self.subTest(args=args), self.assertRaises(ValueError):
                commit(container, *args)
        container.execute_item_batch.assert_not_called()

    def test_acked_send_then_retry(self):
        changes = [{"kind": "Contact"}, event_for("c", 1, "Ada"), event_for("c", 2, "Grace")]
        sender = Mock()
        sender.send_messages.side_effect = [None, ConnectionError("ack lost")]
        with self.assertRaises(ConnectionError):
            relay(changes, sender)
        sender.send_messages.side_effect = None
        relay(changes, sender)
        messages = [call.args[0].raw_amqp_message for call in sender.send_messages.call_args_list]
        self.assertEqual([m.properties.message_id for m in messages], ["c:1", "c:2", "c:1", "c:2"])
        self.assertTrue(all(m.properties.group_id == "c" for m in messages))
        self.assertEqual(json.loads(next(iter(messages[0].body))), changes[1])

    def test_invalid_record_does_not_checkpoint(self):
        with self.assertRaises(ValueError):
            relay([{**event_for("c", 1, "Ada"), "id": "wrong"}], Mock())

    def test_triggers(self):
        from function_app import app
        functions = {f.get_function_name(): f for f in app.get_functions()}
        bindings = {k: json.loads(v.get_function_json())["bindings"][0] for k, v in functions.items()}
        self.assertEqual(bindings["relay_events"]["leaseContainerName"], "outbox-leases")
        self.assertTrue(bindings["relay_events"]["startFromBeginning"])
        self.assertTrue(bindings["consume_contact"]["isSessionsEnabled"])
        retry = functions["relay_events"].get_settings_dict("retry_policy")
        self.assertEqual(int(retry["max_retry_count"]), -1)


@unittest.skipUnless(os.environ.get("OUTBOX_EMULATOR_PORT"), "Set a loopback Cosmos emulator port for integration.")
class Emulator(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        port = int(os.environ["OUTBOX_EMULATOR_PORT"])
        # Authentication enforcement is absent from the preview emulator. Never send this credential to Azure.
        cls.client = CosmosClient(f"http://127.0.0.1:{port}", base64.b64encode(b"emulator").decode(),
                                  enable_endpoint_discovery=False)
        cls.addClassCleanup(cls.client.close)
        cls.db = cls.client.create_database("outbox-test-" + uuid4().hex)
        cls.addClassCleanup(cls.client.delete_database, cls.db.id)
        partition = PartitionKey(path="/contactId")
        cls.source = cls.db.create_container("contact-events", partition_key=partition, default_ttl=-1)
        cls.views = cls.db.create_container("contact-views", partition_key=partition)

    def test_atomic_batch_retries_and_conflicts(self):
        contact = "commands"
        first = commit(self.source, contact, 0, "First")
        second = commit(self.source, contact, 1, "Second")
        self.assertEqual(commit(self.source, contact, 0, "First"), first)
        self.assertEqual(commit(self.source, contact, 1, "Second"), second)
        with self.assertRaises(Conflict):
            commit(self.source, contact, 1, "Conflict")
        self.assertEqual(self.source.read_item("contact", contact)["name"], "Second")
        self.assertEqual(self.source.read_item(second["id"], contact)["ttl"], EVENT_TTL)

    def test_second_batch_operation_rolls_back_first(self):
        contact = "rollback"
        self.source.create_item(event_for(contact, 1, "Other command"))
        with self.assertRaises(Conflict):
            commit(self.source, contact, 0, "New command")
        with self.assertRaises(CosmosResourceNotFoundError):
            self.source.read_item("contact", contact)

    def test_competing_writers_preserve_one_event(self):
        contact = "contention"
        commit(self.source, contact, 0, "Original")
        def change(name):
            try:
                return commit(self.source, contact, 1, name)["name"]
            except Conflict:
                return None
        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(change, ("First writer", "Second writer")))
        winner, = [name for name in results if name]
        self.assertEqual(self.source.read_item("event-2", contact)["name"], winner)
        self.assertEqual(self.source.read_item("contact", contact)["name"], winner)

    def test_projection_order_and_late_replay(self):
        contact = "views"
        one, two = event_for(contact, 1, "One"), event_for(contact, 2, "Two")
        with self.assertRaises(Conflict):
            project(self.views, two)
        for event in [one, one, two, one, two]:
            project(self.views, event)
        with self.assertRaises(Conflict):
            project(self.views, {**two, "name": "Conflicting"})
        view = self.views.read_item("view", contact)
        self.assertEqual((view["version"], view["name"]), (2, "Two"))

    def test_change_feed_to_projection(self):
        contact = "feed"
        commit(self.source, contact, 0, "Before")
        commit(self.source, contact, 1, "After")
        items = self.source.query_items_change_feed(partition_key=contact, start_time="Beginning",
                                                   mode="LatestVersion", max_item_count=100)
        page = list(next(items.by_page()))
        sender = Mock()
        relay(page, sender)
        sent = [call.args[0].raw_amqp_message for call in sender.send_messages.call_args_list]
        messages = [m for m in sent if m.properties.group_id == contact]
        self.assertEqual([m.properties.message_id for m in messages], ["feed:1", "feed:2"])
        for msg in messages:
            project(self.views, json.loads(next(iter(msg.body))))
        self.assertEqual(self.views.read_item("view", contact)["name"], "After")


if __name__ == "__main__":
    unittest.main()
