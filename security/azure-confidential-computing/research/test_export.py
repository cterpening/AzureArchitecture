"""Verify research release decisions using Azurite's real Blob and scoped SAS APIs."""
from datetime import datetime, timedelta, timezone
import hashlib
import os
import unittest
from uuid import uuid4

from azure.core.exceptions import HttpResponseError, ResourceNotFoundError
from azure.storage.blob import BlobClient, BlobServiceClient, ContainerSasPermissions, generate_container_sas

from export import candidate, create_once, encode, name, propose, publish, review


class Principal:
    def __init__(self, test, permissions):
        self.endpoint = test.endpoint
        self.containers = test.containers
        self.sas = {}
        for logical, mode in permissions.items():
            self.sas[logical] = generate_container_sas(
                account_name="devstoreaccount1",container_name=self.containers[logical],account_key=test.key,
                permission=ContainerSasPermissions(read=True,write=mode=="write",create=mode=="write"),
                expiry=datetime.now(timezone.utc)+timedelta(hours=1))

    def get_blob_client(self, container, blob):
        # An unauthorized request uses a valid SAS issued for a different container. Azurite enforces its scope.
        token = self.sas.get(container,next(iter(self.sas.values())))
        return BlobClient(self.endpoint,self.containers[container],blob,credential=token)


class ReleaseTest(unittest.TestCase):
    def setUp(self):
        self.endpoint = os.environ["RESEARCH_AZURITE_URL"]
        if not self.endpoint.startswith("http://127.0.0.1:"):
            raise ValueError("Use a disposable loopback Blob emulator.")
        self.key = os.environ["RESEARCH_AZURITE_KEY"]
        self.admin = BlobServiceClient(self.endpoint,credential=self.key)
        self.addCleanup(self.admin.close)
        prefix = uuid4().hex[:12]
        self.containers = {key:f"{prefix}-{key}" for key in ("source","candidates","reviews","released")}
        for container in self.containers.values():
            client = self.admin.create_container(container)
            self.addCleanup(client.delete_container)
        self.owner = Principal(self,{"source":"write"})
        self.researcher = Principal(self,{"source":"read","candidates":"write"})
        self.reviewer = Principal(self,{"reviews":"write","candidates":"read"})
        self.publisher = Principal(self,{"candidates":"read","reviews":"read","released":"write"})
        self.consumer = Principal(self,{"released":"read"})
        self.study = str(uuid4())
        self.raw = ("subject_id,name,outcome\n" + "".join(
            f"id{i},private-name-{i},{'complete' if i < 6 else 'partial'}\n" for i in range(12))).encode()
        self.owner.get_blob_client("source","entries.csv").upload_blob(self.raw)

    def test_allowed_analysis_and_review(self):
        digest = propose(self.researcher,self.study,"entries.csv")
        result = candidate(self.reviewer,self.study,digest)
        self.assertNotIn(b"private-name",result)
        self.assertEqual(result,encode({"schema":"study-outcome-counts-v1","subjects":12,"counts":{"complete":6,"partial":6,"withdrawn":0}}))
        with self.assertRaises(ResourceNotFoundError):
            publish(self.publisher,self.publisher,self.study,digest)
        review(self.reviewer,self.study,digest,"allow")
        path = publish(self.publisher,self.publisher,self.study,digest)
        self.assertEqual(self.consumer.get_blob_client("released",path).download_blob().readall(),result)
        self.assertEqual(publish(self.publisher,self.publisher,self.study,digest),path)
        with self.assertRaises(HttpResponseError) as caught:
            self.researcher.get_blob_client("released","bypass.csv").upload_blob(self.raw)
        self.assertEqual(caught.exception.status_code,403)
        with self.assertRaises(HttpResponseError) as caught:
            self.publisher.get_blob_client("source","entries.csv").download_blob().readall()
        self.assertEqual(caught.exception.status_code,403)

    def test_raw_input_and_denied_export(self):
        raw_sha = hashlib.sha256(self.raw).hexdigest()
        create_once(self.researcher.get_blob_client("candidates",name(self.study,raw_sha)),self.raw)
        with self.assertRaises(ValueError):
            review(self.reviewer,self.study,raw_sha,"allow")
        review(self.reviewer,self.study,raw_sha,"deny")
        with self.assertRaises(ValueError):
            publish(self.publisher,self.publisher,self.study,raw_sha)
        digest = propose(self.researcher,self.study,"entries.csv")
        review(self.reviewer,self.study,digest,"deny")
        with self.assertRaises(ValueError):
            review(self.reviewer,self.study,digest,"allow")
        with self.assertRaises(ValueError):
            publish(self.publisher,self.publisher,self.study,digest)
        self.assertFalse(list(self.admin.get_container_client(self.containers["released"]).list_blobs()))

    def test_substitution_cross_study_and_small_cells(self):
        digest = propose(self.researcher,self.study,"entries.csv")
        review(self.reviewer,self.study,digest,"allow")
        with self.assertRaises(ResourceNotFoundError):
            publish(self.publisher,self.publisher,str(uuid4()),digest)
        self.researcher.get_blob_client("candidates",name(self.study,digest)).upload_blob(b"substituted",overwrite=True)
        with self.assertRaises(ValueError):
            publish(self.publisher,self.publisher,self.study,digest)
        self.owner.get_blob_client("source","sparse.csv").upload_blob(self.raw.replace(b"partial",b"withdrawn",1))
        with self.assertRaises(ValueError):
            propose(self.researcher,self.study,"sparse.csv")


if __name__ == "__main__":
    unittest.main()
