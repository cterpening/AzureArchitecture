"""Classify immutable PDF/TIFF inputs and commit a page-routing manifest."""
import base64
from hashlib import sha256
import json
from math import isfinite
import re
from urllib.parse import urlsplit
from uuid import UUID

from azure.core import MatchConditions
from azure.cosmos.exceptions import CosmosResourceExistsError, CosmosResourceNotFoundError


MAX_BYTES = 8 * 1024 * 1024
MAX_PAGES = 2000
API_VERSION = "2024-11-30"
SCOPE = "https://cognitiveservices.azure.com/.default"
MODEL = re.compile(r"[A-Za-z0-9][A-Za-z0-9._~-]{1,63}")
FILENAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,179}[.](?:pdf|tif|tiff)", re.IGNORECASE)
ETAG = re.compile(r'(?:"0x[0-9a-fA-F]+"|0x[0-9a-fA-F]+)')


def command(message, classifier):
    if not isinstance(message, dict) or set(message) != {"blob", "etag"}:
        raise ValueError("Send one blob filename and its ETag.")
    blob, etag = message["blob"], message["etag"]
    if not isinstance(blob, str) or not FILENAME.fullmatch(blob):
        raise ValueError("Use a flat PDF or TIFF blob filename.")
    if not isinstance(etag, str) or not ETAG.fullmatch(etag) or len(etag) > 80:
        raise ValueError("Supply the ETag returned by Blob Storage.")
    if not MODEL.fullmatch(classifier):
        raise ValueError("Invalid classifier ID.")
    etag = '"' + etag.strip('"') + '"'
    identity = json.dumps([blob, etag, classifier], separators=(",", ":"))
    return {"id": sha256(identity.encode()).hexdigest(), "blob": blob, "etag": etag, "classifier": classifier}


def page_manifest(source, result):
    pages = result["pages"]
    if not 1 <= len(pages) <= MAX_PAGES:
        raise ValueError("Unsupported page count.")
    expected = set(range(1, len(pages) + 1))
    if any(type(p.get("pageNumber")) is not int for p in pages) or {p["pageNumber"] for p in pages} != expected:
        raise ValueError("The classifier returned an incomplete page inventory.")
    documents = []
    claimed = set()
    for doc in result["documents"]:
        label = doc.get("docType")
        if not isinstance(label, str) or not 1 <= len(label) <= 128:
            raise ValueError("Missing or oversized document type.")
        confidence = doc.get("confidence")
        if type(confidence) not in (float, int) or not isfinite(confidence) or not 0 <= confidence <= 1:
            raise ValueError("Missing or invalid confidence.")
        regions = doc.get("boundingRegions", [])
        if not regions or any(type(r.get("pageNumber")) is not int for r in regions):
            raise ValueError("Document has no usable page numbers.")
        selected = {r["pageNumber"] for r in regions}
        if not selected <= expected or selected & claimed:
            raise ValueError("Document page assignments overlap or exceed the input.")
        claimed.update(selected)
        documents.append({"type": label, "confidence": confidence, "pages": sorted(selected),
                          "route": "review" if confidence < 0.8 else "classified"})
    if claimed != expected:
        raise ValueError("The classifier left one or more pages unassigned.")
    return {**source, "schema": 1, "documents": sorted(documents, key=lambda doc: doc["pages"][0])}


class Classifier:
    def __init__(self, endpoint, credential, session):
        self.endpoint = endpoint.rstrip("/")
        self.credential = credential
        self.session = session

    def request(self, method, url, **kwargs):
        token = self.credential.get_token(SCOPE).token
        result = self.session.request(method, url, headers={"Authorization": f"Bearer {token}"},
                                      timeout=(5, 30), allow_redirects=False, **kwargs)
        result.raise_for_status()
        return result

    def start(self, classifier, payload):
        url = f"{self.endpoint}/documentintelligence/documentClassifiers/{classifier}:analyze"
        response = self.request("POST", url, params={"api-version": API_VERSION, "split": "auto",
                                "_overload": "classifyDocument"},
                                json={"base64Source": base64.b64encode(payload).decode("ascii")})
        if response.status_code != 202:
            raise ValueError("The classifier did not accept the request.")
        location = urlsplit(response.headers["Operation-Location"])
        if location.netloc != urlsplit(self.endpoint).netloc or location.scheme != urlsplit(self.endpoint).scheme:
            raise ValueError("Unexpected operation endpoint.")
        prefix, _, value = location.path.rpartition("/")
        if prefix != f"/documentintelligence/documentClassifiers/{classifier}/analyzeResults":
            raise ValueError("Unexpected operation path.")
        return str(UUID(value))

    def poll(self, classifier, operation):
        url = f"{self.endpoint}/documentintelligence/documentClassifiers/{classifier}/analyzeResults/{UUID(operation)}"
        response = self.request("GET", url, params={"api-version": API_VERSION})
        if response.status_code != 200:
            raise ValueError("Expected a classification status response.")
        result = response.json()
        if result["status"] in {"notStarted", "running"}:
            return None
        if result["status"] != "succeeded":
            raise RuntimeError("Document Intelligence did not complete classification.")
        return result["analyzeResult"]


class Pipeline:
    def __init__(self, incoming, manifests, classifier):
        self.incoming = incoming
        self.manifests = manifests
        self.classifier = classifier

    def begin(self, source):
        try:
            self.manifests.read_item(source["id"], partition_key=source["id"])
            return None  # Another delivery already committed the whole manifest.
        except CosmosResourceNotFoundError:
            pass
        blob = self.incoming.get_blob_client(source["blob"])
        guard = {"etag": source["etag"], "match_condition": MatchConditions.IfNotModified}
        size = blob.get_blob_properties(**guard).size
        if not 1 <= size <= MAX_BYTES:
            raise ValueError("A document must contain 1 byte to 8 MiB.")
        payload = blob.download_blob(**guard).readall()
        return self.classifier.start(source["classifier"], payload)

    def finish(self, task):
        source = task["source"]
        result = self.classifier.poll(source["classifier"], task["operation"])
        if result is None:
            return False
        manifest = page_manifest(source, result)
        try:
            self.manifests.create_item(body=manifest)
        except CosmosResourceExistsError:
            # The same immutable source and classifier key already has a complete record.
            # A conflict never overwrites the first result.
            pass
        return True
