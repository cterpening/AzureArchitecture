"""Analyze one immutable source revision and publish a conditional Cosmos record."""
import base64
import hashlib
import json
import re
import time
from urllib.parse import unquote, urlsplit

import requests
from azure.core import MatchConditions
from azure.core.exceptions import ResourceModifiedError, ResourceNotFoundError
from azure.cosmos import exceptions

API = "2025-11-01"
MAX_BYTES = 8 * 1024 * 1024
SUBJECT = "/blobServices/default/containers/content-input/blobs/"
FINAL = {"indexed", "superseded", "rejected", "needs_review", "reviewed"}


def queue_events(body):
    # Queue messageEncoding is none, so replay tools can send plain JSON as well.
    try:
        value = json.loads(body)
    except (UnicodeDecodeError, json.JSONDecodeError):
        value = json.loads(base64.b64decode(body, validate=True))
    return value if isinstance(value, list) else [value]


def source_record(event, blob_url, topic):
    if event["eventType"] != "Microsoft.Storage.BlobCreated" or event["topic"].lower() != topic.lower():
        raise ValueError("Unexpected event source")
    subject, data = event["subject"], event["data"]
    url = urlsplit(data["url"])
    base = urlsplit(blob_url.rstrip("/") + "/content-input/")
    if ((url.scheme, url.netloc) != (base.scheme, base.netloc) or url.query or url.fragment
            or not url.path.startswith(base.path) or not subject.startswith(SUBJECT)):
        raise ValueError("Unexpected source container")
    name = unquote(url.path[len(base.path):])
    if not name or name not in (subject[len(SUBJECT):], unquote(subject[len(SUBJECT):])):
        raise ValueError("Inconsistent blob identity")
    etag = data["eTag"].strip('"')
    if not etag or not event["id"]:
        raise ValueError("Missing event identity")
    identity = json.dumps([topic.lower(), "content-input", name, etag], ensure_ascii=False).encode()
    return {"id": hashlib.sha256(identity).hexdigest(), "state": "received",
            "source": {"topic": topic, "container": "content-input", "blob": name, "etag": etag,
                       "url": data["url"], "eventId": event["id"]}}


class CosmosIndex:
    def __init__(self, container):
        self.container = container

    def begin(self, row):
        try:
            return self.container.read_item(row["id"], partition_key=row["id"])
        except exceptions.CosmosResourceNotFoundError:
            try:
                return self.container.create_item(row)
            except exceptions.CosmosResourceExistsError:
                return self.container.read_item(row["id"], partition_key=row["id"])

    def save(self, row, **updates):
        body = {k: v for k, v in row.items() if not k.startswith("_")}
        return self.container.replace_item(row["id"], {**body, **updates}, etag=row["_etag"],
                                           match_condition=MatchConditions.IfNotModified)


class InvalidContent(ValueError):
    pass


class BlobSource:
    def __init__(self, service):
        self.service = service

    def read(self, source):
        blob = self.service.get_blob_client(source["container"], source["blob"])
        condition = dict(etag='"' + source["etag"] + '"', match_condition=MatchConditions.IfNotModified)
        props = blob.get_blob_properties(**condition)
        if not 0 < props.size <= MAX_BYTES:
            raise InvalidContent("Input must contain 1 byte to 8 MiB")
        return blob.download_blob(**condition).readall(), props.content_settings.content_type


class Understanding:
    def __init__(self, endpoint, token, session=None):
        self.endpoint = endpoint.rstrip("/")
        self.token = token
        self.session = session or requests.Session()

    def submit(self, analyzer, payload):
        url = f"{self.endpoint}/contentunderstanding/analyzers/{analyzer}:analyze"
        response = self.session.post(url, params={"api-version": API},
                                     json={"inputs": [{"data": base64.b64encode(payload).decode("ascii")}]},
                                     headers={"Authorization": "Bearer " + self.token()}, timeout=60,
                                     allow_redirects=False)
        if response.status_code != 202:
            response.raise_for_status()
            raise ValueError("Expected a Content Understanding operation")
        # Only persist the operation ID. Polling always uses the configured Foundry endpoint.
        location = urlsplit(response.headers["Operation-Location"])
        match = re.fullmatch(r"/contentunderstanding/analyzerResults/([a-zA-Z0-9_-]+)", location.path)
        if (location.scheme, location.netloc) != (urlsplit(self.endpoint).scheme, urlsplit(self.endpoint).netloc) or not match:
            raise ValueError("Unexpected Content Understanding operation location")
        return match[1]

    def result(self, operation):
        response = self.session.get(f"{self.endpoint}/contentunderstanding/analyzerResults/{operation}",
                                    params={"api-version": API}, headers={"Authorization": "Bearer " + self.token()},
                                    timeout=30, allow_redirects=False)
        if response.status_code == 404:
            return {"status": "failed"}
        response.raise_for_status()
        return response.json()


def route(payload, mime, map_intake=False):
    if map_intake and mime == "application/pdf" and payload.startswith(b"%PDF-"):
        return "prebuilt-layout"
    if map_intake and mime in {"audio/wav", "audio/x-wav", "audio/wave"} and payload[:4] == b"RIFF" and payload[8:12] == b"WAVE":
        return "prebuilt-audioSearch"
    if ((mime == "image/png" and payload.startswith(b"\x89PNG\r\n\x1a\n"))
            or (mime == "image/jpeg" and payload.startswith(b"\xff\xd8\xff"))):
        return "product-image-v1"
    raise InvalidContent("Input format or content type is unsupported for this workload")


def project(analyzer, result):
    contents = result["contents"]
    if len(contents) != 1 or contents[0].get("kind") != "image":
        raise ValueError("Expected one image analysis result")
    fields = contents[0]["fields"]
    category = fields["Category"]["valueString"].strip()
    caption = fields["Caption"]["valueString"].strip()
    tags = sorted({item["valueString"].strip().lower() for item in fields["Tags"]["valueArray"]
                   if item["valueString"].strip()})
    if not category or not caption or not tags:
        raise ValueError("Image analyzer omitted classification fields")
    return {"category": category, "caption": caption, "tags": tags}


def process(event, blob_url, topic, blobs, index, ai, intake=None, poll_seconds=240, sleep=time.sleep):
    row = index.begin(source_record(event, blob_url, topic))
    if row["state"] in FINAL:
        return row
    if row["state"] in {"extracted", "mapped"}:
        return intake.finish(row, index)
    if row["state"] == "received":
        try:
            payload, mime = blobs.read(row["source"])
            analyzer = route(payload, mime, map_intake=intake is not None)
        except (ResourceModifiedError, ResourceNotFoundError):
            return index.save(row, state="superseded")
        except InvalidContent as error:
            return index.save(row, state="rejected", reason=str(error))
        operation = ai.submit(analyzer, payload)
        row = index.save(row, state="analyzing", operation=operation, analyzer=analyzer)
    deadline = time.monotonic() + poll_seconds
    while True:
        operation = ai.result(row["operation"])
        status = operation["status"].lower()
        if status == "succeeded":
            if row["analyzer"] != "product-image-v1":
                artifact = intake.store(f"{row['id']}/{row['operation']}/extraction.json", operation["result"])
                row = index.save(row, state="extracted", extraction=artifact)
                return intake.finish(row, index)
            metadata = project(row["analyzer"], operation["result"])
            return index.save(row, state="indexed", metadata=metadata)
        if status in {"failed", "canceled", "cancelled"}:
            index.save(row, state="received", operation=None)
            raise RuntimeError("Content Understanding failed. The next delivery can resubmit the source.")
        if status not in {"running", "notstarted"}:
            raise ValueError("Unexpected analysis status")
        if time.monotonic() >= deadline:
            raise TimeoutError("Analysis is pending. The next delivery will poll the saved operation.")
        sleep(3)
