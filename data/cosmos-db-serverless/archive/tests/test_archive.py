import base64
import importlib
import json
import os
from pathlib import Path
import sys
import unittest
from unittest.mock import Mock, patch
from uuid import uuid4

from azure.core.credentials import AzureNamedKeyCredential
from azure.cosmos import CosmosClient, PartitionKey
from azure.cosmos.exceptions import CosmosResourceNotFoundError
from azure.data.tables import TableServiceClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "app"))
from record import write
from replication import copy, entity, purge, replicate, sweep


class Contract(unittest.TestCase):
    def test_bad_records_fail_before_writing(self):
        good = {"tenantId": "abc", "id": "123", "scanKey": "abc:123", "revision": 1, "expiresAt": 55,
                "payload": {"status": "new"}, "deleted": False}
        tables = [Mock(), Mock()]
        for bad in [{"tenantId": "bad/key"}, {"revision": True}, {"revision": 0}, {"unarchived": 5},
                    {"payload": {"oversize": "ø" * 31000}}, {"deleted": "true"}, {"scanKey": "bad"}]:
            with self.subTest(bad=list(bad)), self.assertRaises(ValueError):
                replicate([{**good, **bad}], tables)
        for table in tables:
            table.get_entity.assert_not_called()

    def test_workers_and_retry_are_separate(self):
        for job in ("replica", "purger"):
            with patch.dict(os.environ, ARCHIVE_ROLE=job):
                sys.modules.pop("function_app", None)
                module = importlib.import_module("function_app")
                func, = module.app.get_functions()
                self.assertEqual(func.get_function_name(), job)
                trigger = json.loads(func.get_function_json())["bindings"][0]
                if job == "replica":
                    self.assertTrue(trigger["startFromBeginning"])
                    self.assertEqual(trigger["leaseContainerName"], "archive-leases")
                    self.assertEqual(func.get_settings_dict("retry_policy")["max_retry_count"], "-1")
                else:
                    self.assertEqual(trigger["schedule"], "0 */5 * * * *")
                    self.assertTrue(trigger["useMonitor"])


@unittest.skipUnless(os.environ.get("ARCHIVE_TEST_PORTS"), "Supply three loopback emulator ports for integration.")
class Integration(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cosmos_port, primary_port, secondary_port = map(int, os.environ["ARCHIVE_TEST_PORTS"].split(","))
        if primary_port == secondary_port:
            raise ValueError("Run two separate Azurite Table emulators.")
        client = CosmosClient(f"http://127.0.0.1:{cosmos_port}", base64.b64encode(b"fixture").decode(),
                              enable_endpoint_discovery=False)
        cls.addClassCleanup(client.close)
        cls.db = client.create_database("archive-" + uuid4().hex)
        cls.addClassCleanup(client.delete_database, cls.db.id)
        cls.tables = []
        for port in (primary_port, secondary_port):
            fixture = AzureNamedKeyCredential("localarchive", base64.b64encode(b"archive-fixture").decode())
            service = TableServiceClient(f"http://127.0.0.1:{port}/localarchive", credential=fixture)
            cls.addClassCleanup(service.close)
            table = service.create_table("A" + uuid4().hex)
            cls.addClassCleanup(service.delete_table, table.table_name)
            cls.tables.append(table)

    def setUp(self):
        self.source = self.db.create_container("hot-" + uuid4().hex, partition_key=PartitionKey("/tenantId"))
        self.checkpoints = self.db.create_container("scan-" + uuid4().hex, partition_key=PartitionKey("/id"))
        self.tenant = uuid4().hex

    def doc(self, key, rev=0, expiry=100, deleted=False):
        return write(self.source, self.tenant, key, {"v": rev + 1, "text": "récord"}, expiry, deleted, rev)

    def test_real_change_feed_reaches_both_tables(self):
        self.doc("feed")
        final = self.doc("feed", rev=1)
        latest = self.source.query_items_change_feed(partition_key=self.tenant, start_time="Beginning", mode="LatestVersion")
        replicate(list(next(latest.by_page())), self.tables)
        for table in self.tables:
            stored = table.get_entity(self.tenant, "feed")
            self.assertEqual(stored["Document"], entity(final)["Document"])
            self.assertEqual(stored["Revision"], 2)

    def test_partial_write_restart_and_stale_replay(self):
        first = self.doc("partial")
        bad_table = Mock()
        bad_table.get_entity.side_effect = ConnectionError("table temporarily unavailable")
        with self.assertRaises(ConnectionError):
            replicate([first], [self.tables[0], bad_table])
        self.assertFalse(purge(self.source, first, self.tables, 100))
        replicate([first], self.tables)
        second = self.doc("partial", rev=1, deleted=True)
        replicate([second, first, second], self.tables)
        conflicting = {**second, "payload": {"v": "wrong"}}
        with self.assertRaises(ValueError):
            replicate([conflicting], self.tables)
        for table in self.tables:
            self.assertTrue(json.loads(table.get_entity(self.tenant, "partial")["Document"])["deleted"])
        self.assertTrue(purge(self.source, second, self.tables, 100))
        with self.assertRaises(CosmosResourceNotFoundError):
            self.source.read_item("partial", self.tenant)
        for table in self.tables:
            self.assertEqual(table.get_entity(self.tenant, "partial")["Revision"], 2)

    def test_purge_uses_source_etag_and_matches_payload(self):
        first = self.doc("race")
        replicate([first], self.tables)
        second = self.doc("race", rev=1)
        self.assertFalse(purge(self.source, first, self.tables, 100))
        self.assertFalse(purge(self.source, second, self.tables, 100))
        self.assertEqual(self.source.read_item("race", self.tenant)["revision"], 2)
        # A differing same-version archive is insufficient even when both table rows exist.
        row = entity(second)
        copy(self.tables[0], row)
        copy(self.tables[1], {**row, "Document": b"something else"})
        self.assertFalse(purge(self.source, second, self.tables, 100))

    def test_cursor_advances_past_lag_and_rescans(self):
        lagging = self.doc("a")
        ready = self.doc("b")
        future = self.doc("c", expiry=201)
        replicate([ready, future], self.tables)
        self.assertEqual(sweep(self.source, self.checkpoints, self.tables, 100, limit=1), (1, 0))
        self.assertEqual(sweep(self.source, self.checkpoints, self.tables, 100, limit=1), (1, 1))
        self.assertEqual(sweep(self.source, self.checkpoints, self.tables, 100, limit=1), (0, 0))
        replicate([lagging], self.tables)
        self.assertEqual(sweep(self.source, self.checkpoints, self.tables, 201, limit=10), (2, 2))
        self.assertEqual(self.checkpoints.read_item("purge", "purge")["after"], "")
        self.assertEqual(self.tables[1].get_entity(self.tenant, "c")["Revision"], 1)

    def test_checkpoint_waits_for_table_outage(self):
        expired = self.doc("outage")
        replicate([expired], self.tables)
        bad_table = Mock()
        bad_table.get_entity.side_effect = ConnectionError("table unavailable")
        with self.assertRaises(ConnectionError):
            sweep(self.source, self.checkpoints, [self.tables[0], bad_table], 100)
        with self.assertRaises(CosmosResourceNotFoundError):
            self.checkpoints.read_item("purge", "purge")
        self.assertEqual(sweep(self.source, self.checkpoints, self.tables, 100), (1, 1))


if __name__ == "__main__":
    unittest.main()
