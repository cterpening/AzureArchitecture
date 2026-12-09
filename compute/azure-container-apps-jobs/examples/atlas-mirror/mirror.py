"""Publish one MongoDB collection to a Fabric open-mirroring landing zone."""
import json
import os
import re
from uuid import UUID, uuid4

from azure.core.exceptions import ResourceExistsError
from azure.identity import ManagedIdentityCredential
from azure.storage.blob import BlobServiceClient
from bson import ObjectId, json_util
import pyarrow as pa
import pyarrow.parquet as parquet
from pymongo import ASCENDING, DESCENDING, MongoClient, ReturnDocument
from pymongo.errors import DuplicateKeyError
from pymongo.read_concern import ReadConcern
from pymongo.write_concern import WriteConcern


STATE_COLLECTION = "__fabric_mirror_state"
ROWS_PER_FILE = 128
MAX_ROW_BYTES = 4 * 1024 * 1024
MAX_BATCH_BYTES = 6 * 1024 * 1024
METADATA = b'{"keyColumns":["source_id"]}'
SCHEMA = pa.schema([("source_id", pa.string()), ("document_json", pa.string()),
                    ("__rowMarker__", pa.int32())])


def row(key, document):
    if not isinstance(key, ObjectId):
        raise ValueError("This starter supports ObjectId keys only.")
    payload = None
    if document is not None:
        if document["_id"] != key:
            raise ValueError("Change key and document ID differ.")
        payload = json_util.dumps(document, json_options=json_util.CANONICAL_JSON_OPTIONS,
                                  separators=(",", ":"))
        if len(payload.encode("utf-8")) > MAX_ROW_BYTES:
            raise ValueError("A source document exceeds this starter's 4 MiB JSON limit.")
    return {"source_id": str(key), "document_json": payload, "__rowMarker__": 2 if document is None else 4}


def change_row(event):
    action = event["operationType"]
    if action == "delete":
        return row(event["documentKey"]["_id"], None)
    if action not in {"insert", "update", "replace"} or not event.get("fullDocument"):
        raise ValueError(f"Reconcile the source change before continuing: {action}")
    return row(event["documentKey"]["_id"], event["fullDocument"])


def encode(rows):
    buffer = pa.BufferOutputStream()
    parquet.write_table(pa.Table.from_pylist(rows, schema=SCHEMA), buffer, compression="snappy")
    return buffer.getvalue().to_pybytes()


def fits(rows, size, item):
    extra = len((item["document_json"] or "").encode("utf-8")) + 64
    return not rows or size + extra <= MAX_BATCH_BYTES, extra


def next_batch(source, progress, limit):
    rows = []
    size = 0
    next_position = dict(progress)
    if progress["phase"] == "initial":
        bounds = {"$lte": progress["end"]}
        if progress.get("after") is not None:
            bounds["$gt"] = progress["after"]
        with source.database.client.start_session() as session:
            session.advance_operation_time(progress["start"])
            with source.find({"_id": bounds}, session=session).sort("_id", ASCENDING).limit(limit) as docs:
                for doc in docs:
                    item = row(doc["_id"], doc)
                    accepted, extra = fits(rows, size, item)
                    if not accepted:
                        break
                    rows.append(item)
                    size += extra
                    next_position["after"] = doc["_id"]
        if not rows or next_position["after"] == progress["end"]:
            next_position["phase"] = "changes"
    else:
        token = progress.get("token")
        args = {"resume_after": token} if token is not None else {"start_at_operation_time": progress["start"]}
        with source.watch(full_document="required", max_await_time_ms=1000, batch_size=limit, **args) as stream:
            while len(rows) < limit:
                event = stream.try_next()
                if event is None:
                    if stream.resume_token is not None:
                        next_position["token"] = stream.resume_token
                    break
                item = change_row(event)
                accepted, extra = fits(rows, size, item)
                if not accepted:
                    break
                rows.append(item)
                size += extra
                next_position["token"] = stream.resume_token
    return rows, next_position


def publish_once(blob, data):
    try:
        blob.upload_blob(data, overwrite=False)
    except ResourceExistsError:
        if blob.download_blob().readall() != data:
            raise RuntimeError("Landing-zone file conflicts with the pending batch. Check table ownership.")


class Mirror:
    def __init__(self, source, workspace, item, table, container):
        if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{0,79}", table):
            raise ValueError("Use a simple Fabric table name.")
        if source.name == STATE_COLLECTION:
            raise ValueError("The checkpoint collection cannot also be the source.")
        self.source = source.with_options(read_concern=ReadConcern("majority"))
        self.states = source.database.get_collection(STATE_COLLECTION, write_concern=WriteConcern("majority"),
                                                     read_concern=ReadConcern("majority"))
        self.target = f"{workspace}/{item}/{table}"
        self.prefix = f"{item}/Files/LandingZone/{table}/"
        self.container = container
        self.owner = uuid4().hex

    def initialize(self):
        topology = self.source.database.client.admin.command("hello")
        if topology.get("msg") == "isdbgrid" or not topology.get("setName"):
            raise ValueError("Connect to a replica set. The mirror requires a collection-wide unique ObjectId.")
        if self.states.find_one({"_id": self.target}) is not None:
            return
        if next(iter(self.container.list_blobs(name_starts_with=self.prefix)), None):
            # A concurrent first run may have claimed the table while this call was in flight.
            if self.states.find_one({"_id": self.target}) is not None:
                return
            raise RuntimeError("A new checkpoint requires an empty landing-zone table.")
        if not self.source.options().get("changeStreamPreAndPostImages", {}).get("enabled"):
            raise ValueError("Enable change-stream post-images on the source collection before starting.")
        with self.source.database.client.start_session() as session:
            if self.source.find_one({"_id": {"$not": {"$type": "objectId"}}}, {"_id": 1}, session=session):
                raise ValueError("The source collection contains a non-ObjectId key.")
            last = self.source.find_one({}, {"_id": 1}, sort=[("_id", DESCENDING)], session=session)
            start = session.operation_time
            if start is None:
                raise RuntimeError("The source must support replicated reads and change streams.")
        progress = {"phase": "initial" if last else "changes", "end": last["_id"] if last else None,
                    "start": start}
        try:
            self.states.insert_one({"_id": self.target, "source": self.source.full_name, "progress": progress,
                                    "sequence": 1, "owner": None})
        except DuplicateKeyError:
            pass

    def update(self, fields, unset=()):
        change = {"$set": fields}
        if unset:
            change["$unset"] = {name: "" for name in unset}
        if self.states.update_one({"_id": self.target, "owner": self.owner}, change).matched_count != 1:
            raise RuntimeError("Checkpoint ownership changed. Stop this writer.")

    def run(self, max_batches=20, limit=ROWS_PER_FILE):
        if not (1 <= limit <= ROWS_PER_FILE and max_batches >= 1):
            raise ValueError("Invalid batch limits.")
        self.initialize()
        state = self.states.find_one_and_update({"_id": self.target, "source": self.source.full_name, "owner": None},
                                                {"$set": {"owner": self.owner}}, return_document=ReturnDocument.AFTER)
        if state is None:
            raise RuntimeError("Checkpoint busy or assigned to another source. Inspect its owner.")
        written = 0
        try:
            publish_once(self.container.get_blob_client(self.prefix + "_metadata.json"), METADATA)
            for _ in range(max_batches):
                if "pending" not in state:
                    rows, position = next_batch(self.source, state["progress"], limit)
                    if not rows:
                        self.update({"progress": position})
                        if state["progress"]["phase"] == "changes":
                            break
                        state["progress"] = position
                        continue
                    state["pending"] = {"bytes": encode(rows), "next": position}
                    self.update({"pending": state["pending"]})
                sequence = state["sequence"]
                blob = self.container.get_blob_client(self.prefix + f"{sequence:020d}.parquet")
                publish_once(blob, state["pending"]["bytes"])
                state["progress"] = state["pending"]["next"]
                state["sequence"] += 1
                self.update({"progress": state["progress"], "sequence": state["sequence"]}, unset=["pending"])
                del state["pending"]
                written += 1
        finally:
            self.update({"owner": None})
        return written


def main():
    workspace = str(UUID(os.environ["FABRIC_WORKSPACE_ID"]))
    item = str(UUID(os.environ["FABRIC_MIRROR_ID"]))
    with MongoClient(os.environ["ATLAS_URI"], tls=True, serverSelectionTimeoutMS=15000) as client:
        source = client[os.environ["ATLAS_DATABASE"]][os.environ["ATLAS_COLLECTION"]]
        with ManagedIdentityCredential(client_id=os.environ["AZURE_CLIENT_ID"]) as credential:
            with BlobServiceClient("https://onelake.blob.fabric.microsoft.com", credential) as service:
                mirror = Mirror(source, workspace, item, os.environ["FABRIC_TABLE"], service.get_container_client(workspace))
                print(f"Published {mirror.run()} Parquet file(s).", flush=True)


if __name__ == "__main__":
    main()
