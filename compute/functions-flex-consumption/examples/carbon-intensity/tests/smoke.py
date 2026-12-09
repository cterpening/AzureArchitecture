"""Exercise the running local Functions host and Azurite. Requires azure-storage-blob."""
import json
import os
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4

from azure.core.exceptions import ResourceExistsError
from azure.storage.blob import BlobServiceClient


def exercise(base_url, storage):
    for container in ("measurements", "scores"):
        try:
            storage.create_container(container)
        except ResourceExistsError:
            pass

    identifier = str(uuid4())
    key = identifier + ".json"
    sample = (Path(__file__).resolve().parents[1] / "measurement.json").read_bytes()
    changed = json.dumps({**json.loads(sample), "completedUnits": 401}).encode()
    raw = storage.get_blob_client("measurements", key)
    score = storage.get_blob_client("scores", key)

    def submit(payload, expected):
        request = Request(f"{base_url}/api/measurements/{identifier}", method="PUT", data=payload,
                          headers={"Content-Type": "application/json"})
        try:
            response = urlopen(request, timeout=20)
        except HTTPError as error:
            response = error
        with response:
            body = response.read()
            assert response.status == expected, (response.status, body[:500])
            return body

    submit(b"{}", 400)
    submit(b" " * 65537, 413)
    assert not raw.exists() and not score.exists()
    # Seed a raw record with no result to reproduce interruption between writes.
    raw.upload_blob(sample)
    result = submit(sample, 201)
    assert json.loads(result)["gramsCo2ePerUnit"] == 23
    assert submit(sample, 200) == result
    submit(changed, 409)
    assert raw.download_blob().readall() == sample and score.download_blob().readall() == result
    identifier = str(uuid4())
    submit(sample, 201)
    assert storage.get_blob_client("measurements", identifier + ".json").exists()
    print("Passed new measurement, repeat, partial-write recovery, conflict, validation and request limit.")


if __name__ == "__main__":
    port = int(os.environ.get("SCI_SMOKE_PORT", "7071"))
    storage = BlobServiceClient.from_connection_string(
        os.environ.get("SCI_SMOKE_STORAGE", "UseDevelopmentStorage=true"), api_version="2023-11-03")
    if storage.account_name != "devstoreaccount1":
        raise ValueError("This test seeds records in a local Azurite account.")
    exercise(f"http://127.0.0.1:{port}", storage)
