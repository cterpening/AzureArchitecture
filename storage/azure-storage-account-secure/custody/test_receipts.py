"""Exercise the deployed data path against a disposable loopback Azurite Blob service."""
import concurrent.futures
import hashlib
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from uuid import uuid4

from azure.core.exceptions import ResourceExistsError
from azure.storage.blob import BlobServiceClient
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

from receipts import Case, FIRST, canonical


class ReceiptTest(unittest.TestCase):
    def setUp(self):
        endpoint = os.environ["CUSTODY_AZURITE_URL"]
        if not endpoint.startswith("http://127.0.0.1:"):
            raise ValueError("Run the destructive test against an isolated loopback Azurite service.")
        self.service = BlobServiceClient(endpoint, credential=os.environ["CUSTODY_AZURITE_KEY"])
        self.addCleanup(self.service.close)
        self.container = self.service.create_container("test-" + uuid4().hex)
        self.addCleanup(self.container.delete_container)
        self.keys = {name:Ed25519PrivateKey.generate() for name in ("alice","bob","carol")}
        self.case = Case(self.container, "sample", {name:key.public_key() for name,key in self.keys.items()})
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.source = Path(temp.name) / "synthetic.img"
        self.source.write_bytes(bytes(range(256)) * 8192)
        with self.source.open("rb") as stream:
            self.digest = hashlib.file_digest(stream, "sha256").hexdigest()

    def test_collect_offer_accept_and_verify(self):
        first = self.case.append("collect","alice",self.keys["alice"],FIRST,source=self.source)
        self.assertEqual(first, self.case.append("collect","alice",self.keys["alice"],FIRST,source=self.source))
        self.assertEqual(self.case.verify(first,self.digest)["holder"], "alice")
        with self.assertRaises(ValueError):
            self.case.append("offer","bob",self.keys["bob"],first,recipient="alice")
        offered = self.case.append("offer","alice",self.keys["alice"],first,recipient="bob")
        self.assertEqual(self.case.verify(offered,self.digest)["offered_to"], "bob")
        with self.assertRaises(ValueError):
            self.case.append("accept","carol",self.keys["carol"],offered)
        accepted = self.case.append("accept","bob",self.keys["bob"],offered)
        self.assertEqual(self.case.verify(accepted,self.digest)["holder"], "bob")
        with self.assertRaises(ValueError):
            self.case.verify(offered,self.digest)
        self.container.delete_blob("cases/sample/receipts/00000003.json")
        with self.assertRaises(ValueError):
            self.case.verify(accepted,self.digest)

    def test_competing_handoffs_and_immutable_slots(self):
        first = self.case.append("collect","alice",self.keys["alice"],FIRST,source=self.source)
        def offer(recipient):
            try:
                return self.case.append("offer","alice",self.keys["alice"],first,recipient=recipient)
            except (ResourceExistsError, ValueError):
                return None
        with concurrent.futures.ThreadPoolExecutor(2) as pool:
            results = list(pool.map(offer, ("bob","carol")))
        winner, = [result for result in results if result]
        self.assertEqual(self.case.verify(winner,self.digest)["receipts"],2)
        with self.assertRaises(ResourceExistsError):
            self.container.upload_blob("cases/sample/receipts/00000001.json",b"replacement",overwrite=False)

    def test_tamper_detection(self):
        first = self.case.append("collect","alice",self.keys["alice"],FIRST,source=self.source)
        with self.assertRaises(ValueError):
            self.case.append("offer","alice",self.keys["carol"],first,recipient="bob")
        with self.assertRaises(ValueError):
            self.case.verify(first,"f"*64)
        blob = self.container.get_blob_client("cases/sample/receipts/00000001.json")
        receipt = json.loads(blob.download_blob().readall())
        receipt["event"]["utc"] = "2000-01-01T00:00:00+00:00"
        blob.upload_blob(canonical(receipt),overwrite=True)
        with self.assertRaises(InvalidSignature):
            self.case.verify(first,self.digest)

    def test_remote_image_changed(self):
        first = self.case.append("collect","alice",self.keys["alice"],FIRST,source=self.source)
        self.case.image(self.digest).upload_blob(b"tampered",overwrite=True)
        with self.assertRaises(ValueError):
            self.case.verify(first,self.digest)


if __name__ == "__main__":
    unittest.main()
