"""Versioned Document Intelligence training, evaluation, promotion and extraction."""
from hashlib import sha256
from io import BytesIO
import json
import re

from azure.ai.documentintelligence import models as di
from azure.core import MatchConditions
from azure.core.exceptions import ResourceExistsError, ResourceNotFoundError
from azure.storage.blob import ContentSettings

from forms import FIELDS, HOLDOUT, TRAIN, render


API = "2024-11-30"
VERSION = re.compile(r"[a-z][a-z0-9-]{0,40}-v[1-9][0-9]{0,5}")
TRAINING = "model-training"
RELEASES = "model-releases"
MIN_CONFIDENCE = 0.75
MAX_BYTES = 12 * 1024 * 1024


def encode(value):
    return json.dumps(value, separators=(",", ":"), ensure_ascii=False, sort_keys=True, allow_nan=False).encode()


def checked_id(model_id):
    if not VERSION.fullmatch(model_id):
        raise ValueError("Supply a versioned model ID such as warehouse-v1.")
    return model_id


def save_once(blob, data, mime):
    try:
        blob.upload_blob(data, overwrite=False, content_settings=ContentSettings(content_type=mime))
    except ResourceExistsError:
        if blob.download_blob().readall() != data:
            raise ValueError(f"Conflicting immutable artifact: {blob.blob_name}")


def await_result(poller, seconds):
    result = poller.result(timeout=seconds)
    if result is None or not poller.done():
        raise TimeoutError("Document Intelligence operation has not completed.")
    return result


def analyze(client, model_id, data):
    poller = client.begin_analyze_document(model_id, BytesIO(data), content_type="application/octet-stream")
    result = await_result(poller, 240).as_dict()
    if result.get("modelId") != model_id:
        raise ValueError("Analysis returned a different model ID.")
    return result


def labels(name, expected, layout):
    if len(layout.get("pages", [])) != 1:
        raise ValueError("Expected exactly one page in the training form.")
    page = layout["pages"][0]
    result = []
    for field, value in zip(FIELDS, expected):
        words = [w for w in page.get("words", []) if w["content"] == value]
        if len(words) != 1:
            raise ValueError(f"Layout must identify exactly one word for {field} on {name}.")
        word = words[0]
        polygon = word.get("polygon", [])
        if len(polygon) != 8 or min(page["width"], page["height"]) <= 0:
            raise ValueError("Missing word or page geometry.")
        box = [round(n / (page["width"] if i % 2 == 0 else page["height"]), 8) for i, n in enumerate(polygon)]
        if not all(0 <= n <= 1 for n in box):
            raise ValueError("Word bounds fall outside the training page.")
        result.append({"label": field, "key": None, "value": [{"page": page["pageNumber"], "text": value, "boundingBoxes": [box]}]})
    return {"document": name, "labels": result}


def assemble(client, training):
    samples = [(f"transfer-{i}.png", values, render(*values)) for i, values in enumerate(TRAIN, 1)]
    schema = {"fields": [{"fieldKey": name, "fieldType": "string", "fieldFormat": "not-specified"} for name in FIELDS]}
    spec = {"api": API, "mode": "template", "schema": schema,
            "files": [[name, values, sha256(data).hexdigest()] for name, values, data in samples]}
    fingerprint = sha256(encode(spec)).hexdigest()
    prefix = "transfer/" + fingerprint + "/"
    hashes = {"fields.json": sha256(encode(schema)).hexdigest()}
    save_once(training.get_blob_client(prefix + "fields.json"), encode(schema), "application/json")
    for name, expected, data in samples:
        hashes[name] = sha256(data).hexdigest()
        save_once(training.get_blob_client(prefix + name), data, "image/png")
        ocr = training.get_blob_client(prefix + name + ".ocr.json")
        try:
            layout = json.loads(ocr.download_blob().readall())["analyzeResult"]
        except ResourceNotFoundError:
            layout = analyze(client, "prebuilt-layout", data)
            wrapped = encode({"status": "succeeded", "analyzeResult": layout})
            # Concurrent OCRs may disagree. Use the first persisted response to generate labels.
            try:
                ocr.upload_blob(wrapped, overwrite=False, content_settings=ContentSettings(content_type="application/json"))
            except ResourceExistsError:
                layout = json.loads(ocr.download_blob().readall())["analyzeResult"]
        if layout.get("modelId") != "prebuilt-layout" or layout.get("apiVersion") != API:
            raise ValueError("Cached layout does not match the training definition.")
        label_data = encode(labels(name, expected, layout))
        save_once(training.get_blob_client(prefix + name + ".labels.json"), label_data, "application/json")
        hashes[name + ".labels.json"] = sha256(label_data).hexdigest()
        hashes[name + ".ocr.json"] = sha256(encode(layout)).hexdigest()
    actual_names = {b.name[len(prefix):] for b in training.list_blobs(name_starts_with=prefix)}
    if actual_names != set(hashes):
        raise ValueError("The training prefix contains missing or unexpected files.")
    return sha256(encode(hashes)).hexdigest(), prefix


def build(admin, client, training, model_id):
    checked_id(model_id)
    digest, prefix = assemble(client, training)
    try:
        result = admin.get_model(model_id)
    except ResourceNotFoundError:
        request = di.BuildDocumentModelRequest(model_id=model_id, build_mode="template",
                                              azure_blob_source=di.AzureBlobContentSource(container_url=training.url, prefix=prefix),
                                              tags={"trainingSha256": digest}, allow_overwrite=False)
        try:
            await_result(admin.begin_build_document_model(request), 1800)
        except ResourceExistsError:
            pass
        result = admin.get_model(model_id)
    if result.model_id != model_id or (result.tags or {}).get("trainingSha256") != digest:
        raise ValueError("This model ID belongs to a different training definition.")
    return digest


def extracted(result):
    documents = result.get("documents") or []
    if len(documents) != 1:
        raise ValueError("Expected one recognized transfer document.")
    result_fields = {}
    for name in FIELDS:
        field = documents[0].get("fields", {}).get(name) or {}
        confidence = field.get("confidence")
        value = field.get("valueString")
        if not isinstance(value, str) or not value or not isinstance(confidence, (int, float)) or not MIN_CONFIDENCE <= confidence <= 1:
            raise ValueError(f"Missing or low-confidence field: {name}")
        result_fields[name] = value
    return result_fields


def promoted(releases, model_id):
    record = json.loads(releases.get_blob_client(checked_id(model_id) + ".json").download_blob().readall())
    if (record.get("modelId") != model_id or record.get("apiVersion") != API or
            not re.fullmatch(r"[0-9a-f]{64}", record.get("trainingSha256", "")) or
            record.get("evaluated") != len(HOLDOUT) or record.get("minimumConfidence") != MIN_CONFIDENCE):
        raise ValueError("Release manifest is inconsistent with this extraction contract.")
    return record


def publish(admin, client, training, releases, model_id):
    digest = build(admin, client, training, model_id)
    expected = {"modelId": model_id, "trainingSha256": digest, "apiVersion": API, "evaluated": len(HOLDOUT),
                "minimumConfidence": MIN_CONFIDENCE,
                "evaluationSha256": sha256(encode([[v, sha256(render(*v)).hexdigest()] for v in HOLDOUT])).hexdigest()}
    try:
        record = promoted(releases, model_id)
        if record != expected:
            raise ValueError("Release already refers to a different evaluation.")
        return record
    except ResourceNotFoundError:
        pass
    for values in HOLDOUT:
        if extracted(analyze(client, model_id, render(*values))) != dict(zip(FIELDS, values)):
            raise ValueError("Held-out values differ from the labeled expectation.")
    save_once(releases.get_blob_client(model_id + ".json"), encode(expected), "application/json")
    return expected


def scan(admin, client, storage, model_id):
    record = promoted(storage.get_container_client(RELEASES), model_id)
    model = admin.get_model(model_id)
    if model.model_id != model_id or (model.tags or {}).get("trainingSha256") != record["trainingSha256"]:
        raise ValueError("The model currently served differs from the promoted training definition.")
    source = storage.get_container_client("documents")
    results = storage.get_container_client("results")
    failures = []
    completed = 0
    for item in source.list_blobs():
        if not item.name.lower().endswith((".png", ".pdf", ".jpg", ".jpeg", ".tif", ".tiff")):
            continue
        key = sha256(encode([item.name, item.etag])).hexdigest()
        dest = results.get_blob_client(f"custom/{model_id}/{key}.json")
        if dest.exists():
            continue
        try:
            if not 0 < item.size <= MAX_BYTES:
                raise ValueError("Input exceeds the single-document size limit.")
            original = source.get_blob_client(item.name)
            content = original.download_blob(etag=item.etag, match_condition=MatchConditions.IfNotModified).readall()
            values = extracted(analyze(client, model_id, content))
            data = encode({"modelId": model_id, "trainingSha256": record["trainingSha256"], "source": item.name,
                           "etag": item.etag, "sha256": sha256(content).hexdigest(), "fields": values})
            try:
                dest.upload_blob(data, overwrite=False, content_settings=ContentSettings(content_type="application/json"))
            except ResourceExistsError:
                pass
            completed += 1
        except Exception as error:
            failures.append(key + ":" + type(error).__name__)
    if failures:
        raise RuntimeError("Failed input versions " + ", ".join(failures))
    return completed
