"""Reconcile an immutable fixed-record batch into a restartable Azure Blob control total."""
import argparse
import json
import re

from azure.core import MatchConditions
from azure.core.exceptions import ResourceExistsError, ResourceModifiedError, ResourceNotFoundError
from azure.identity import ManagedIdentityCredential
from azure.storage.blob import BlobClient


WIDTH = 18
RECORD = re.compile(r"[A-Z0-9]{8}([CD])([0-9]{9})\Z")


def apply_records(state, data):
    if len(data) % WIDTH:
        raise ValueError("The file ends in a partial record.")
    for index in range(0, len(data), WIDTH):
        text = data[index:index + WIDTH].decode("cp037")
        match = RECORD.fullmatch(text)
        if not match:
            raise ValueError(f"Invalid account, C/D flag or unsigned display amount at record {state['next_record'] + 1}.")
        key = "credit" if match[1] == "C" else "debit"
        state[key + "_cents"] += int(match[2])
        state[key + "_count"] += 1
        state["next_record"] += 1


def reconcile(source, control, chunk_records=1000, after_commit=None):
    if not 1 <= chunk_records <= 100000:
        raise ValueError("Use a checkpoint size between 1 and 100000 records.")
    if (source.account_name, source.container_name, source.blob_name) == (control.account_name, control.container_name, control.blob_name):
        raise ValueError("Input and checkpoint must be separate blobs.")
    source_info = source.get_blob_properties()
    if source_info.size % WIDTH:
        raise ValueError("Input length must be an exact multiple of the fixed record length.")
    source_keys = {"blob": [source.account_name, source.container_name, source.blob_name], "etag": source_info.etag,
                   "size_bytes": source_info.size, "layout": "cp037-account8-direction1-cents9-v1"}
    while True:
        try:
            download = control.download_blob()
            state = json.loads(download.readall())
            if state["source"] != source_keys:
                raise ValueError("This control belongs to a different source object, ETag or record layout.")
            if state["complete"]:
                return state
            expected = download.properties.etag
        except ResourceNotFoundError:
            state = {"source": source_keys, "next_record": 0, "credit_cents": 0, "debit_cents": 0,
                     "credit_count": 0, "debit_count": 0, "complete": False}
            expected = None

        offset = state["next_record"] * WIDTH
        length = min(chunk_records * WIDTH, source_info.size - offset)
        if length:
            data = source.download_blob(offset=offset, length=length, etag=source_info.etag,
                                        match_condition=MatchConditions.IfNotModified).readall()
            if len(data) != length:
                raise ValueError("Incomplete range read. The checkpoint has not advanced.")
            apply_records(state, data)
        state["complete"] = state["next_record"] * WIDTH == source_info.size
        if state["complete"]:
            state["net_cents"] = state["credit_cents"] - state["debit_cents"]
        body = json.dumps(state, separators=(",", ":"), sort_keys=True).encode()
        try:
            if expected is None:
                control.upload_blob(body, overwrite=False)
            else:
                control.upload_blob(body, overwrite=True, etag=expected, match_condition=MatchConditions.IfNotModified)
        except (ResourceExistsError, ResourceModifiedError):
            # A concurrent delivery committed first. Re-read its cursor and totals together.
            continue
        if after_commit:
            after_commit(state["next_record"])
        if state["complete"]:
            return state


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True)
    parser.add_argument("--control", required=True)
    parser.add_argument("--identity-client-id", required=True)
    args = parser.parse_args()
    with ManagedIdentityCredential(client_id=args.identity_client_id) as identity:
        source = BlobClient.from_blob_url(args.source, credential=identity)
        control = BlobClient.from_blob_url(args.control, credential=identity)
        print(json.dumps(reconcile(source, control), indent=2))
