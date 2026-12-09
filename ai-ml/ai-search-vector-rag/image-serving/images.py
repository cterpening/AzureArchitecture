"""Prepare and query the managed Blob image-serving pipeline."""
import argparse
import json
from pathlib import Path
import re
import time
from urllib.parse import unquote, urlsplit

from azure.core import MatchConditions
from azure.core.exceptions import HttpResponseError
from azure.identity import DefaultAzureCredential
from azure.search.documents import SearchClient
from azure.search.documents.indexes import SearchIndexClient
from azure.search.documents.indexes import models as indexes
from azure.search.documents.knowledgebases import KnowledgeBaseRetrievalClient
from azure.search.documents.knowledgebases import models as kb
from azure.storage.blob import ContainerClient


SOURCE = "document-images-v1"
BASE = "document-image-answers-v1"
ASSETS = "image-assets"
API = "2026-11-01-preview"
MAX_BYTES = 8 * 1024 * 1024


def definitions(cfg, chat_deployment, chat_model, embedding_deployment):
    def model(deployment, name):
        return indexes.AzureOpenAIVectorizerParameters(resource_url=cfg["foundry_endpoint"],
                                                      deployment_name=deployment, model_name=name)

    chat = indexes.KnowledgeBaseAzureOpenAIModel(azure_open_ai_parameters=model(chat_deployment, chat_model))
    ingestion = kb.KnowledgeSourceIngestionParameters(
        content_extraction_mode="standard", disable_image_verbalization=False,
        ai_services=kb.AIServices(uri=cfg["foundry_endpoint"]),
        embedding_model=kb.KnowledgeSourceAzureOpenAIVectorizer(
            azure_open_ai_parameters=model(embedding_deployment, "text-embedding-3-large")),
        chat_completion_model=chat,
        asset_store=kb.AssetStore(connection_string="ResourceId=" + cfg["asset_storage_id"], container_name=ASSETS),
    )
    source = indexes.AzureBlobKnowledgeSource(name=SOURCE, azure_blob_parameters=indexes.AzureBlobKnowledgeSourceParameters(
        connection_string="ResourceId=" + cfg["source_storage_id"], container_name="documents", ingestion_parameters=ingestion))
    base = indexes.KnowledgeBase(name=BASE, knowledge_sources=[indexes.KnowledgeSourceReference(name=SOURCE, enable_image_serving=True)],
                                 output_mode="answerSynthesis", retrieval_reasoning_effort=kb.KnowledgeRetrievalMediumReasoningEffort(),
                                 models=[chat])
    return source, base


def ensure_definition(definition, create, get):
    try:
        return create(definition)
    except HttpResponseError as exc:
        if exc.status_code not in (400, 409, 412):
            raise
        try:
            current = get(definition.name)
        except HttpResponseError:
            raise exc
    # The service adds read-only fields and defaults. Check every declared input on replay.
    def includes(actual, expected):
        if isinstance(expected, dict):
            return isinstance(actual, dict) and all(k in actual and includes(actual[k], v) for k, v in expected.items())
        if isinstance(expected, list):
            return isinstance(actual, list) and len(actual) == len(expected) and all(includes(a, b) for a, b in zip(actual, expected))
        return actual == expected

    if not includes(current.as_dict(), definition.as_dict()):
        raise ValueError(f"{definition.name} already exists with a different definition.")
    return current


def prepare(client, cfg, chat_deployment, chat_model, embedding_deployment):
    source, base = definitions(cfg, chat_deployment, chat_model, embedding_deployment)
    created = ensure_definition(source, client.create_knowledge_source, client.get_knowledge_source)
    resources = created.azure_blob_parameters.created_resources
    if not resources or not resources.get("index"):
        raise RuntimeError("The managed knowledge source did not return its generated index.")
    ensure_definition(base, client.create_knowledge_base, client.get_knowledge_base)
    return dict(resources)


def wait_for_ingestion(client, timeout=1800, interval=15):
    deadline = time.monotonic() + timeout
    while True:
        status = client.get_knowledge_source_status(SOURCE).as_dict()
        current = status.get("currentSynchronizationState")
        state = current or status.get("lastSynchronizationState") or {}
        if state.get("itemsUpdatesFailed") or state.get("errors") or status.get("synchronizationStatus") == "error":
            raise RuntimeError("Managed ingestion reported failures. Inspect the source status and generated indexer.")
        if current is None and state.get("endTime"):
            return state
        if time.monotonic() >= deadline:
            raise TimeoutError("Managed ingestion has not finished. Check the generated indexer and rerun wait.")
        time.sleep(min(interval, max(0, deadline - time.monotonic())))


def retrieve(client, question, use_images):
    if not 1 <= len(question.strip()) <= 2000:
        raise ValueError("Use a question between 1 and 2000 characters.")
    request = kb.KnowledgeBaseRetrievalRequest(
        messages=[kb.KnowledgeBaseMessage(role="user", content=[kb.KnowledgeBaseMessageTextContent(text=question)])],
        knowledge_source_params=[kb.AzureBlobKnowledgeSourceParams(knowledge_source_name=SOURCE, enable_image_serving=use_images)],
        include_activity=True, output_mode="answerSynthesis")
    result = client.retrieve(request).as_dict()
    return {
        "answer": "\n".join(c["text"] for m in result.get("response", []) for c in m["content"] if c.get("type") == "text"),
        "citations": [{"id": ref["id"], "blob_url": ref["blobUrl"]} for ref in result.get("references", []) if ref.get("blobUrl")],
        "image_activity": [a["imageServing"] for a in result.get("activity", []) if a.get("imageServing") is not None],
    }


def blob_name(reference, asset_endpoint):
    if not isinstance(reference, str) or not reference or len(reference) > 4096:
        raise ValueError("Invalid indexed asset reference.")
    parsed = urlsplit(reference)
    if parsed.scheme == "https":
        if parsed.netloc != urlsplit(asset_endpoint).netloc or parsed.query or parsed.fragment:
            raise ValueError("Asset reference has an unexpected endpoint or query.")
        path = unquote(parsed.path)
        if not path.startswith("/" + ASSETS + "/"):
            raise ValueError("Asset reference has an unexpected container.")
        name = path[len(ASSETS) + 2:]
    else:
        # Managed projections can prefix relative blob names with a numeric projection identifier.
        name = re.sub(r"^[0-9]+(?:[.][0-9]+)*:", "", unquote(reference))
    if (not name or any(chunk in ("", ".", "..") for chunk in name.split("/")) or
            any(c in name for c in "\\:%?#;") or any(ord(c) < 32 for c in name)):
        raise ValueError("Invalid projected blob name.")
    return name


def cited_image(search, assets, cfg, question, citations):
    urls = {item["blob_url"] for item in citations}
    for hit in search.search(search_text=question, select=["blob_url", "snippet", "image_path"], top=25):
        if hit.get("blob_url") not in urls:
            continue
        refs = hit.get("image_path") or []
        if isinstance(refs, str):
            refs = [refs]
        for ref in refs:
            if not ref:
                continue
            name = blob_name(ref.split(";", 1)[0], cfg["asset_endpoint"])
            blob = assets.get_blob_client(name)
            props = blob.get_blob_properties()
            if not 0 < props.size <= MAX_BYTES:
                raise ValueError("Projected image exceeds the 8 MiB display limit or is empty.")
            data = blob.download_blob(etag=props.etag, match_condition=MatchConditions.IfNotModified).readall()
            mime = props.content_settings.content_type
            if not ((mime == "image/png" and data.startswith(b"\x89PNG\r\n\x1a\n")) or
                    (mime == "image/jpeg" and data.startswith(b"\xff\xd8\xff"))):
                raise ValueError("Expected a PNG or JPEG projected image.")
            return hit["blob_url"], name, data
    raise LookupError("No cited document had a projected image among the matching index results.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--settings", type=Path, required=True, help="JSON output image_settings or imageSettings.value")
    sub = parser.add_subparsers(dest="command", required=True)
    setup = sub.add_parser("prepare")
    setup.add_argument("--chat-model", required=True)
    setup.add_argument("--chat-deployment", required=True)
    setup.add_argument("--embedding-deployment", required=True)
    sub.add_parser("wait")
    ask = sub.add_parser("ask")
    ask.add_argument("question")
    ask.add_argument("--text-only", action="store_true")
    ask.add_argument("--index", help="Generated index printed by prepare, required with --save-image")
    ask.add_argument("--save-image", type=Path, help="New output file for an image from a cited document")
    args = parser.parse_args()
    cfg = json.loads(args.settings.read_text(encoding="utf-8-sig"))
    with DefaultAzureCredential() as credential:
        endpoint = cfg["search_endpoint"]
        if args.command in ("prepare", "wait"):
            with SearchIndexClient(endpoint, credential, api_version=API) as index:
                if args.command == "prepare":
                    result = prepare(index, cfg, args.chat_deployment, args.chat_model, args.embedding_deployment)
                else:
                    result = wait_for_ingestion(index)
                print(json.dumps(result, default=str))
            return
        if args.save_image and not args.index:
            parser.error("--save-image requires --index from the release operator")
        with KnowledgeBaseRetrievalClient(endpoint, credential, knowledge_base_name=BASE, api_version=API) as client:
            result = retrieve(client, args.question, not args.text_only)
        print(json.dumps(result, ensure_ascii=False))
        if args.save_image:
            with SearchClient(endpoint, args.index, credential, api_version=API) as search, ContainerClient(
                    cfg["asset_endpoint"], ASSETS, credential=credential) as assets:
                citation, name, data = cited_image(search, assets, cfg, args.question, result["citations"])
            with args.save_image.open("xb") as dest:
                dest.write(data)
            print(json.dumps({"source": citation, "asset": name, "bytes": len(data)}))


if __name__ == "__main__":
    main()
