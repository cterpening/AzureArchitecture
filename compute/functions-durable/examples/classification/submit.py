"""Upload an immutable PDF/TIFF and enqueue a reference with the caller's Entra identity."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re

from azure.core.exceptions import ResourceExistsError
from azure.identity import DefaultAzureCredential
from azure.servicebus import ServiceBusClient, ServiceBusMessage
from azure.storage.blob import BlobServiceClient

from workflow import MAX_BYTES


def submit(path, incoming, queue):
    suffix = path.suffix.lower()
    if suffix not in {".pdf", ".tif", ".tiff"}:
        raise ValueError("Choose a PDF or TIFF file.")
    with path.open("rb") as stream:
        data = stream.read(MAX_BYTES + 1)
    if not 1 <= len(data) <= MAX_BYTES:
        raise ValueError("Choose a nonempty file of at most 8 MiB.")
    name = sha256(data).hexdigest() + suffix
    blob = incoming.get_blob_client(name)
    try:
        etag = blob.upload_blob(data, overwrite=False)["etag"]
    except ResourceExistsError:
        download = blob.download_blob(offset=0, length=MAX_BYTES + 1)
        if download.readall() != data:
            raise ValueError("A different object occupies the content-addressed filename.")
        etag = download.properties.etag
    queue.send_messages(ServiceBusMessage(json.dumps({"blob": name, "etag": etag}),
                                          content_type="application/json"))
    return name, etag


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", type=Path)
    parser.add_argument("--storage-account", required=True)
    parser.add_argument("--namespace", required=True, help="Service Bus namespace name")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-z0-9]{3,24}", args.storage_account) or not re.fullmatch(r"[a-zA-Z][a-zA-Z0-9-]{4,48}[a-zA-Z0-9]", args.namespace):
        parser.error("Use the account and namespace names from the template.")
    with DefaultAzureCredential() as identity:
        with BlobServiceClient(f"https://{args.storage_account}.blob.core.windows.net", identity) as storage:
            with ServiceBusClient(f"{args.namespace}.servicebus.windows.net", identity) as bus:
                with bus.get_queue_sender("classify") as sender:
                    name, etag = submit(args.file, storage.get_container_client("incoming-documents"), sender)
    print(f"Queued {name} at ETag {etag}")


if __name__ == "__main__":
    main()
