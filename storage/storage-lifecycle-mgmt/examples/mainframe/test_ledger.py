import base64
import json
import os
from pathlib import Path
import socket
import subprocess
import tempfile
import time
import unittest
import uuid
from unittest.mock import patch

from azure.core.exceptions import ResourceModifiedError
from azure.storage.blob import BlobClient, BlobServiceClient

from test_transfer import AZURITE, SOURCE, docker
from transfer import RAW, RECORDS, archive, load_ledger


class Ledger(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        workspace = tempfile.TemporaryDirectory()
        cls.addClassCleanup(workspace.cleanup)
        cls.work = Path(workspace.name)
        key = base64.b64encode(os.urandom(32)).decode()
        account = "ledgertest"
        config = f"{account}:{key}"
        if entry := os.getenv("AZURITE_BLOB_JS"):
            with socket.socket() as sock:
                sock.bind(("127.0.0.1", 0))
                port = sock.getsockname()[1]
            process = subprocess.Popen(
                ["node", entry, "--blobHost", "127.0.0.1", "--blobPort", str(port),
                 "--location", str(cls.work), "--skipApiVersionCheck", "--disableTelemetry"],
                env={**os.environ, "AZURITE_ACCOUNTS": config},
            )
            cls.addClassCleanup(process.wait, timeout=15)
            cls.addClassCleanup(process.terminate)
        else:
            container = docker("run", "-d", "-p", "127.0.0.1::10000", "-e", f"AZURITE_ACCOUNTS={config}",
                               AZURITE, "azurite-blob", "--blobHost", "0.0.0.0", "--skipApiVersionCheck")
            cls.addClassCleanup(docker, "rm", "-f", "-v", container)
            port = docker("port", container, "10000/tcp").rsplit(":", 1)[1]
        cls.service = BlobServiceClient(f"http://127.0.0.1:{port}/{account}", credential=key, retry_total=0)
        cls.addClassCleanup(cls.service.close)
        deadline = time.monotonic() + 30
        while True:
            try:
                cls.service.get_service_properties()
                break
            except Exception:
                if time.monotonic() >= deadline:
                    raise
                time.sleep(0.2)
        for name in (RAW, RECORDS):
            cls.service.create_container(name)

    def setUp(self):
        self.dataset = "LEDGER." + uuid.uuid4().hex
        self.blob = self.service.get_blob_client(RECORDS, f"ledgers/{self.dataset}/current.json")
        self.stage("G0001V00", SOURCE)

    def stage(self, generation, data):
        file = self.work / self.dataset
        file.write_bytes(data)
        archive(self.service, file, self.dataset, generation, 12)

    def load(self, generation, previous, count, cents):
        return load_ledger(self.service, self.dataset, generation, previous, count, cents)

    def test_initial_incremental_and_replayed_load(self):
        first = self.load("G0001V00", None, 2, 12333)
        self.assertEqual(self.load("G0001V00", None, 2, 12333), first)
        self.stage("G0002V00", "ACCT0001".encode("cp037") + bytes.fromhex("0001230c")
                   + "ACCT0003".encode("cp037") + bytes.fromhex("0000099d"))
        second = self.load("G0002V00", "G0001V00", 3, 1119)
        snapshot = json.loads(self.blob.download_blob().readall())
        self.assertEqual(snapshot["balances_cents"], {"ACCT0001": 1230, "ACCT0002": -12, "ACCT0003": -99})
        self.assertEqual(snapshot["receipt"], second)
        self.assertEqual(self.load("G0002V00", "G0001V00", 3, 1119), second)
        with self.assertRaisesRegex(ValueError, "checkpoint"):
            self.load("G0001V00", None, 2, 12333)
        with self.assertRaisesRegex(ValueError, "preceding"):
            self.load("G0004V00", "G0002V00", 3, 1119)

    def test_reject_bad_source_or_totals_before_commit(self):
        with self.assertRaisesRegex(ValueError, "control totals"):
            self.load("G0001V00", None, 2, 0)
        self.assertFalse(self.blob.exists())
        self.load("G0001V00", None, 2, 12333)
        before = self.blob.get_blob_properties().etag
        self.stage("G0002V00", SOURCE + SOURCE[:12])
        with self.assertRaisesRegex(ValueError, "distinct nonempty"):
            self.load("G0002V00", "G0001V00", 2, 12333)
        self.assertEqual(self.blob.get_blob_properties().etag, before)

    def test_concurrent_write_cannot_overwrite_an_advanced_checkpoint(self):
        self.load("G0001V00", None, 2, 12333)
        self.stage("G0002V00", SOURCE)
        original_upload = BlobClient.upload_blob
        def commit_competing_write(client, data, **kwargs):
            original_upload(client, b"another writer committed first", overwrite=True)
            return original_upload(client, data, **kwargs)

        with patch.object(BlobClient, "upload_blob", commit_competing_write), self.assertRaises(ResourceModifiedError):
            self.load("G0002V00", "G0001V00", 2, 12333)
        self.assertEqual(self.blob.download_blob().readall(), b"another writer committed first")
