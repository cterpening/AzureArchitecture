"""Process independent forms, with a replayable result and Cosmos index per page."""
from hashlib import sha256
from io import BytesIO
import json

from azure.core.exceptions import ResourceExistsError, ResourceNotFoundError
from azure.cosmos.exceptions import CosmosResourceExistsError
from azure.storage.blob import ContentSettings
from pypdf import PdfReader, PdfWriter

MAX_INPUT_BYTES = 8 * 1024 * 1024
MAX_PAGES = 20
ANALYSIS_API = "2024-11-30"


def create_blob(blob, data, media_type):
    try:
        blob.upload_blob(data, overwrite=False, content_settings=ContentSettings(content_type=media_type))
        return True
    except ResourceExistsError:
        return False


def invoice_index(result, document_id, page_number, total_pages, result_path):
    # Keep the indexed document small. The result blob retains the full typed response.
    extracted = []
    for document in result.get("documents", [])[:8]:
        fields = {}
        for name, field in document.get("fields", {}).items():
            if name in {"InvoiceId", "InvoiceDate", "VendorName", "InvoiceTotal"}:
                fields[name] = {"text": (field.get("content") or "")[:512], "confidence": field.get("confidence")}
        extracted.append({"type": document["docType"], "fields": fields})
    return {"id": str(page_number), "documentId": document_id, "page": page_number, "pageCount": total_pages,
            "modelId": result["modelId"], "resultBlob": result_path, "forms": extracted}


def process(stream, storage, analyzer, index, model):
    data = stream.read(MAX_INPUT_BYTES + 1)
    if len(data) > MAX_INPUT_BYTES or not data.startswith(b"%PDF-"):
        raise ValueError("Expected a PDF of at most 8 MiB.")
    reader = PdfReader(BytesIO(data), strict=True)
    if reader.is_encrypted or not 1 <= len(reader.pages) <= MAX_PAGES:
        raise ValueError("Expected an unencrypted PDF of 1 to 20 pages.")
    # Repeated delivery of identical bytes through the same model produces one document.
    digest = sha256(data).hexdigest()
    document_id = sha256(f"{digest}:{model}:{ANALYSIS_API}".encode()).hexdigest()
    for number, page in enumerate(reader.pages, start=1):
        stem = f"{document_id}/{number:04d}"
        result_path = stem + ".json"
        result_blob = storage.get_blob_client("pdf-results", result_path)
        try:
            result = json.loads(result_blob.download_blob().readall())
        except ResourceNotFoundError:
            writer = PdfWriter()
            writer.add_page(page)
            output = BytesIO()
            writer.write(output)
            pdf = output.getvalue()
            create_blob(storage.get_blob_client("pdf-pages", stem + ".pdf"), pdf, "application/pdf")
            poller = analyzer.begin_analyze_document(model, BytesIO(pdf))
            result = poller.result().as_dict()
            if result.get("modelId") != model:
                raise ValueError("Unexpected model in Document Intelligence result.")
            if not create_blob(result_blob, json.dumps(result, ensure_ascii=False).encode(), "application/json"):
                # A competing delivery finished first. Index the exact stored result.
                result = json.loads(result_blob.download_blob().readall())
        if result.get("modelId") != model:
            raise ValueError("Stored analysis uses a different model.")
        item = invoice_index(result, document_id, number, len(reader.pages), result_path)
        try:
            index.create_item(item)
        except CosmosResourceExistsError:
            existing = index.read_item(item["id"], partition_key=document_id)
            if any(existing.get(key) != value for key, value in item.items()):
                raise ValueError("Stored Cosmos record conflicts with the persisted analysis.")
    return document_id
