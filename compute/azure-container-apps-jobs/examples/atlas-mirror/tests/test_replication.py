"""Exercise real MongoDB change streams and Blob calls in the isolated Compose network."""
import base64
import os
import unittest
from unittest.mock import patch
from uuid import uuid4

from azure.storage.blob import BlobServiceClient
from bson import ObjectId, json_util
from pymongo import MongoClient
from pymongo.errors import OperationFailure
from pyarrow import BufferReader, parquet

from mirror import Mirror, STATE_COLLECTION


@unittest.skipUnless(os.environ.get("MIRROR_TEST_SERVICES") == "1", "requires disposable Compose services")
class ReplicationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with MongoClient("mongodb://mongo:27017/?directConnection=true", serverSelectionTimeoutMS=30000) as admin:
            try:
                admin.admin.command("replSetInitiate", {"_id": "mirror", "members": [{"_id": 0, "host": "mongo:27017"}]})
            except OperationFailure as exc:
                if exc.code != 23:  # AlreadyInitialized
                    raise
        cls.client = MongoClient("mongodb://mongo:27017/?replicaSet=mirror", serverSelectionTimeoutMS=30000)
        cls.client.admin.command("ping")
        key = base64.b64encode(bytes(range(64))).decode()
        cls.storage = BlobServiceClient("http://azurite:10000/mirror", credential={"account_name": "mirror", "account_key": key},
                                        api_version="2023-11-03")
        cls.addClassCleanup(cls.client.close)
        cls.addClassCleanup(cls.storage.close)

    def setUp(self):
        name = uuid4().hex
        self.source = self.client["test_" + name].create_collection("invoices", changeStreamPreAndPostImages={"enabled": True})
        self.container = self.storage.create_container(name)
        self.mirror = Mirror(self.source, name, "item", "Invoices", self.container)
        self.addCleanup(self.client.drop_database, self.source.database.name)
        self.addCleanup(self.container.delete_container)

    def test_unsupported_topology_cannot_create_or_resume_a_checkpoint(self):
        states = self.source.database[STATE_COLLECTION]
        for previous_run in (False, True):
            if previous_run:
                self.mirror.initialize()
            before = states.find_one({"_id": self.mirror.target})
            for reply in ({"msg": "isdbgrid"}, {"ok": 1}):
                with self.subTest(previous_run=previous_run, reply=reply):
                    with patch.object(type(self.client.admin), "command", return_value=reply) as command:
                        with self.assertRaisesRegex(ValueError, "replica set"):
                            self.mirror.run()
                        command.assert_called_once_with("hello")
                    self.assertEqual(states.find_one({"_id": self.mirror.target}), before)
                    self.assertEqual(list(self.container.list_blobs()), [])

    def files(self):
        files = [p.name for p in self.container.list_blobs() if p.name.endswith(".parquet")]
        self.assertEqual(files, [self.mirror.prefix + f"{i:020d}.parquet" for i in range(1, len(files) + 1)])
        return [parquet.read_table(BufferReader(self.container.download_blob(p).readall())).to_pylist() for p in files]

    def test_changes_during_initial_load_and_restart(self):
        a, b, c = ObjectId(), ObjectId(), ObjectId()
        self.source.insert_many([{"_id": a, "v": 1}, {"_id": b, "v": 2}])
        self.assertEqual(self.mirror.run(max_batches=1, limit=1), 1)
        self.source.update_one({"_id": a}, {"$set": {"v": 3}})
        self.source.delete_one({"_id": b})
        self.source.insert_one({"_id": c, "v": 4})
        self.source.replace_one({"_id": c}, {"_id": c, "v": 5})
        self.mirror.run(limit=1)
        rows = [r for batch in self.files() for r in batch]
        latest = {}
        for r in rows:
            if r["__rowMarker__"] == 2:
                latest.pop(r["source_id"], None)
            else:
                latest[r["source_id"]] = json_util.loads(r["document_json"])["v"]
        self.assertEqual(latest, {str(a): 3, str(c): 5})
        self.assertIn((str(b), 2), [(r["source_id"], r["__rowMarker__"]) for r in rows])
        self.assertEqual(self.mirror.run(), 0)

    def test_recovers_after_acknowledged_upload_before_checkpoint(self):
        self.source.insert_one({"_id": ObjectId(), "v": 1})
        update = self.mirror.update
        def interrupt(fields, unset=()):
            if "pending" in unset:
                raise OSError("interrupted after upload")
            update(fields, unset)
        with patch.object(self.mirror, "update", side_effect=interrupt), self.assertRaises(OSError):
            self.mirror.run()
        state = self.source.database[STATE_COLLECTION].find_one({})
        self.assertEqual(state["sequence"], 1)
        self.assertIn("pending", state)
        first_upload = self.files()
        self.assertEqual(self.mirror.run(max_batches=1), 1)
        self.assertEqual(len(first_upload), 1)
        self.assertEqual(self.files(), first_upload)
        state = self.source.database[STATE_COLLECTION].find_one({})
        self.assertNotIn("pending", state)

    def test_refuses_conflicting_upload_and_retains_pending_batch(self):
        self.source.insert_one({"_id": ObjectId()})
        self.mirror.initialize()
        self.container.upload_blob(self.mirror.prefix + "00000000000000000001.parquet", b"other owner")
        with self.assertRaisesRegex(RuntimeError, "conflicts"):
            self.mirror.run()
        self.assertEqual(self.source.database[STATE_COLLECTION].find_one({})["sequence"], 1)
        self.assertEqual(self.container.download_blob(self.mirror.prefix + "00000000000000000001.parquet").readall(), b"other owner")

    def test_exclusive_writer_and_foreign_destination(self):
        self.mirror.initialize()
        states = self.source.database[STATE_COLLECTION]
        states.update_one({"_id": self.mirror.target}, {"$set": {"owner": "another-writer"}})
        with self.assertRaisesRegex(RuntimeError, "busy"):
            self.mirror.run()
        self.assertEqual(states.find_one({})["owner"], "another-writer")
        other = Mirror(self.source, self.container.container_name, "item", "Other", self.container)
        self.container.upload_blob(other.prefix + "_metadata.json", b'{}')
        with self.assertRaisesRegex(RuntimeError, "empty landing-zone"):
            other.initialize()

    def test_missing_post_images_and_incompatible_key(self):
        fresh = self.source.database.create_collection("no_images")
        with self.assertRaisesRegex(ValueError, "post-images"):
            Mirror(fresh, self.container.container_name, "item", "Other", self.container).run()
        self.source.insert_one({"_id": 3})
        with self.assertRaisesRegex(ValueError, "non-ObjectId"):
            self.mirror.run()
        self.assertEqual(self.files(), [])
