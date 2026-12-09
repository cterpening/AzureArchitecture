"""Real binary SFTP, Blob, restore and record conversion against disposable loopback containers."""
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

from azure.storage.blob import BlobServiceClient
import paramiko

from sftp_transfer import connect, receive, return_file
from transfer import archive, convert, decode_record, manifest_name, restore, validate_layout, RAW, RECORDS

SSH = "lscr.io/linuxserver/openssh-server@sha256:ae9a29b4d2cc60991396f770ada9b63bff70dbbdc270975db8abf0d319109dcf"
AZURITE = "mcr.microsoft.com/azure-storage/azurite@sha256:647c63a91102a9d8e8000aab803436e1fc85fbb285e7ce830a82ee5d6661cf37"
LAYOUT = json.loads(Path(__file__).with_name("layout.json").read_text(encoding="utf-8"))
SOURCE = "ACCT0001".encode("cp037") + bytes.fromhex("0012345c") + "ACCT0002".encode("cp037") + bytes.fromhex("0000012d")


def docker(*args):
    return subprocess.check_output(["docker", *args], text=True, encoding="utf-8").strip()


class Conversion(unittest.TestCase):
    def test_supported_numeric_signs_and_scale(self):
        layout = {"encoding": "cp500", "fields": [{"name": "x", "bytes": 2, "type": "packed", "scale": 3}]}
        validate_layout(layout, 2)
        self.assertEqual(decode_record(bytes.fromhex("012f"), layout), {"x": "0.012"})
        with self.assertRaisesRegex(ValueError, "decimal"):
            decode_record(bytes.fromhex("01ad"), layout)

    def test_invalid_layout_and_dataset(self):
        with self.assertRaisesRegex(ValueError, "LRECL"):
            validate_layout(LAYOUT, 11)
        with self.assertRaisesRegex(ValueError, "identifiers"):
            manifest_name("../OTHER", "G0001")


class Transfer(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(temp.cleanup)
        cls.work = Path(temp.name)
        cls.key = cls.work / "transfer-key"
        client_key = paramiko.RSAKey.generate(2048)
        client_key.write_private_key_file(str(cls.key))
        account, secret = "mainframetest", base64.b64encode(os.urandom(32)).decode()
        cls.ssh_id = docker("run", "-d", "-p", "127.0.0.1::2222", "-e", "USER_NAME=transfer",
                            "-e", "PASSWORD_ACCESS=false", "-e", "PUBLIC_KEY=ssh-rsa " + client_key.get_base64(), SSH)
        cls.addClassCleanup(docker, "rm", "-f", "-v", cls.ssh_id)
        blob_id = docker("run", "-d", "-p", "127.0.0.1::10000", "-e", f"AZURITE_ACCOUNTS={account}:{secret}",
                         AZURITE, "azurite-blob", "--blobHost", "0.0.0.0", "--skipApiVersionCheck")
        cls.addClassCleanup(docker, "rm", "-f", "-v", blob_id)
        cls.port = int(docker("port", cls.ssh_id, "2222/tcp").rsplit(":", 1)[1])
        blob_port = int(docker("port", blob_id, "10000/tcp").rsplit(":", 1)[1])
        cls.service = BlobServiceClient(f"http://127.0.0.1:{blob_port}/{account}", credential=secret, retry_total=0)
        cls.addClassCleanup(cls.service.close)
        cls.hosts = cls.work / "known_hosts"
        deadline = time.monotonic() + 90
        while time.monotonic() < deadline:
            try:
                for port in (cls.port, blob_port):
                    with socket.create_connection(("127.0.0.1", port), timeout=1):
                        pass
                host_key = docker("exec", cls.ssh_id, "cat", "/config/ssh_host_keys/ssh_host_ed25519_key.pub")
                cls.hosts.write_text(f"[127.0.0.1]:{cls.port} {host_key}\n", encoding="ascii")
                with connect("127.0.0.1", cls.port, "transfer", cls.hosts, cls.key):
                    cls.service.get_service_properties()
                break
            except Exception:
                if time.monotonic() + 1 >= deadline:
                    raise
                time.sleep(1)
        cls.service.create_container(RAW)
        cls.service.create_container(RECORDS)

    def setUp(self):
        self.dataset = "AUDIT." + uuid.uuid4().hex.upper()
        self.source = self.work / self.dataset
        self.source.write_bytes(SOURCE)
        self.generation = "G0001V00"

    def test_sftp_binary_replication_conversion_and_verified_return(self):
        remote = self.dataset + ".fb"
        with connect("127.0.0.1", self.port, "transfer", self.hosts, self.key) as sftp:
            sftp.put(str(self.source), remote)
            archived = receive(sftp, self.service, remote, self.dataset, self.generation, 12)
            self.assertEqual((archived["records"], archived["bytes"]), (2, 24))
            self.assertEqual(receive(sftp, self.service, remote, self.dataset, self.generation, 12), archived)
            returned = remote + ".restored"
            for _ in range(2):
                return_file(sftp, self.service, returned, self.dataset, self.generation)
            with sftp.open(returned, "rb") as saved:
                self.assertEqual(saved.read(), SOURCE)
            with sftp.open(returned, "wb") as changed:
                changed.write(b"preserve the existing file")
            with self.assertRaisesRegex(ValueError, "different bytes"):
                return_file(sftp, self.service, returned, self.dataset, self.generation)
        view = convert(self.service, self.dataset, self.generation, LAYOUT)
        self.assertEqual(convert(self.service, self.dataset, self.generation, LAYOUT), view)
        contents = self.service.get_blob_client(RECORDS, view["blob"]).download_blob().readall()
        self.assertEqual([json.loads(line) for line in contents.splitlines()],
                         [{"account": "ACCT0001", "amount": "123.45"}, {"account": "ACCT0002", "amount": "-0.12"}])

    def test_restart_after_content_upload_and_reject_generation_change(self):
        from transfer import store_once
        def interrupt(*args):
            store_once(*args)
            raise RuntimeError("transfer interrupted before manifest")
        with patch("transfer.store_once", side_effect=interrupt), self.assertRaises(RuntimeError):
            archive(self.service, self.source, self.dataset, self.generation, 12)
        raw = self.service.get_container_client(RAW)
        self.assertFalse(raw.get_blob_client(manifest_name(self.dataset, self.generation)).exists())
        archive(self.service, self.source, self.dataset, self.generation, 12)
        self.source.write_bytes(SOURCE[::-1])
        with self.assertRaisesRegex(ValueError, "already names different"):
            archive(self.service, self.source, self.dataset, self.generation, 12)

    def test_failed_restore_does_not_overwrite_a_file(self):
        archived = archive(self.service, self.source, self.dataset, self.generation, 12)
        target = self.work / (self.dataset + ".restored")
        target.write_bytes(b"keep")
        with self.assertRaisesRegex(ValueError, "different data"):
            restore(self.service, self.dataset, self.generation, target)
        self.assertEqual(target.read_bytes(), b"keep")
        # A manifest/mismatched digest must be rejected before publishing a local file.
        raw = self.service.get_blob_client(RAW, manifest_name(self.dataset, self.generation))
        archived["bytes"] += 1
        raw.upload_blob(json.dumps(archived), overwrite=True)
        with self.assertRaisesRegex(ValueError, "Invalid archive manifest"):
            restore(self.service, self.dataset, self.generation, target)
        self.assertEqual(target.read_bytes(), b"keep")

    def test_partial_record_and_invalid_packed_field_do_not_publish(self):
        self.source.write_bytes(SOURCE[:-1])
        with self.assertRaisesRegex(ValueError, "within a fixed"):
            archive(self.service, self.source, self.dataset, self.generation, 12)
        self.source.write_bytes(SOURCE[:-1] + b"\xff")
        archive(self.service, self.source, self.dataset, self.generation, 12)
        with self.assertRaisesRegex(ValueError, "Invalid packed"):
            convert(self.service, self.dataset, self.generation, LAYOUT)
        records = self.service.get_container_client(RECORDS)
        self.assertFalse(list(records.list_blobs(name_starts_with=f"datasets/{self.dataset}/")))

    def test_unknown_server_key_rejected(self):
        unknown = self.work / "unknown_hosts"
        unknown.touch()
        with self.assertRaises(paramiko.SSHException):
            with connect("127.0.0.1", self.port, "transfer", unknown, self.key):
                self.fail("Untrusted host accepted")


if __name__ == "__main__":
    unittest.main()
