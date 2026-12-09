"""Analyze call recordings and index individual, time-cited utterances."""
import argparse
from hashlib import sha256
import json
import logging
import math
import os
import re

from azure.ai.contentunderstanding import ContentUnderstandingClient
from azure.ai.contentunderstanding.models import AnalysisInput
from azure.core import MatchConditions
from azure.core.exceptions import HttpResponseError, ResourceExistsError, ResourceNotFoundError
from azure.identity import DefaultAzureCredential, ManagedIdentityCredential, get_bearer_token_provider
from azure.search.documents import SearchClient
from azure.search.documents.indexes import SearchIndexClient
from azure.search.documents.indexes.models import (
    HnswAlgorithmConfiguration, SearchField, SearchIndex, VectorSearch, VectorSearchProfile,
)
from azure.search.documents.models import VectorizedQuery
from azure.storage.blob import BlobServiceClient, ContentSettings
from openai import OpenAI


ANALYZER = "prebuilt-callCenter"
INDEX = "call-passages-v1"
DIMENSIONS = 256
MAX_BYTES = 16 * 1024 * 1024
BATCH_SIZE = 16
RECORDING = re.compile(r"([a-f0-9]{64})[.]wav")
LOG = logging.getLogger(__name__)


def schema():
    return SearchIndex(name=INDEX, fields=[
        SearchField(name="id", type="Edm.String", key=True, filterable=True),
        SearchField(name="recording", type="Edm.String", filterable=True),
        SearchField(name="speaker", type="Edm.String", filterable=True),
        SearchField(name="startMs", type="Edm.Int64"),
        SearchField(name="endMs", type="Edm.Int64"),
        SearchField(name="text", type="Edm.String", searchable=True),
        SearchField(name="topics", type="Collection(Edm.String)", searchable=True, filterable=True),
        SearchField(name="vector", type="Collection(Edm.Single)", searchable=True,
                    vector_search_dimensions=DIMENSIONS, vector_search_profile_name="calls"),
    ], vector_search=VectorSearch(algorithms=[HnswAlgorithmConfiguration(name="hnsw")],
                                  profiles=[VectorSearchProfile(name="calls", algorithm_configuration_name="hnsw")]))


def prepare(indexes):
    expected = schema()
    try:
        actual = indexes.get_index(INDEX)
    except ResourceNotFoundError:
        try:
            indexes.create_index(expected)
            return
        except HttpResponseError as conflict:
            if conflict.status_code not in (400, 409):
                raise
            try:
                actual = indexes.get_index(INDEX)
            except ResourceNotFoundError:
                raise conflict
    fields = {f.name: f for f in actual.fields}
    for field in expected.fields:
        other = fields.get(field.name)
        if other is None or any(getattr(other, attr) != getattr(field, attr)
                                for attr in ("type", "vector_search_dimensions", "vector_search_profile_name")):
            raise ValueError(f"Incompatible {INDEX} field: {field.name}")
        if any(getattr(field, attr) and not getattr(other, attr) for attr in ("key", "filterable", "searchable")):
            raise ValueError(f"Incompatible {INDEX} field settings: {field.name}")


def transcript(recording, result):
    if result.get("analyzerId") != ANALYZER or not result.get("contents"):
        raise ValueError("The expected call-center analyzer did not return any content.")
    segments = []
    for segment in result["contents"]:
        if segment["kind"] != "audioVisual" or not segment.get("transcriptPhrases"):
            raise ValueError("The recording needs a speaker-separated transcript.")
        fields = segment.get("fields", {})
        # Preserve typed fields (including source grounding, when returned) for reporting.
        summary = fields.get("Summary", {}).get("valueString")
        sentiment = fields.get("Sentiment", {}).get("valueString")
        if not isinstance(summary, str) or not summary or not isinstance(sentiment, str) or not sentiment:
            raise ValueError("The analyzer did not return a summary and sentiment. Inspect the recording.")
        topics = [entry["valueString"] for entry in fields.get("Topics", {}).get("valueArray", [])]
        phrases = []
        for item in segment["transcriptPhrases"]:
            start, end = item.get("startTimeMs"), item.get("endTimeMs")
            speaker, text = item.get("speaker"), item.get("text")
            if (type(start) is not int or type(end) is not int or not 0 <= start < end
                    or not isinstance(text, str) or not 1 <= len(text.strip()) <= 4000
                    or not isinstance(speaker, str) or not speaker.strip()):
                raise ValueError("Invalid or ungrounded transcript phrase.")
            phrases.append({"speaker": speaker, "startMs": start, "endMs": end, "text": text})
        segments.append({"summary": summary, "sentiment": sentiment, "topics": topics,
                         "fields": fields, "phrases": phrases})
    return {"schema": 1, "recording": recording, "analyzer": ANALYZER, "segments": segments}


def analyze(client, recording, audio):
    poller = client.begin_analyze(ANALYZER, inputs=[AnalysisInput(data=audio, mime_type="audio/wav")],
                                processing_location="geography", model_deployments={
                                    "prebuilt-analyzer-completion": os.getenv("CALL_COMPLETION_DEPLOYMENT", "chat-model"),
                                    "prebuilt-analyzer-embedding": "call-embeddings",
                                })
    result = poller.result(timeout=1200)
    if result is None or not poller.done():
        raise TimeoutError("Call analysis did not complete within 20 minutes.")
    return transcript(recording, result.as_dict())


def embeddings(client, texts):
    response = client.embeddings.create(model="call-embeddings", input=texts, dimensions=DIMENSIONS,
                                        encoding_format="float")
    values = sorted(response.data, key=lambda item: item.index)
    if [item.index for item in values] != list(range(len(texts))):
        raise ValueError("The embedding response did not cover each requested phrase.")
    vectors = [item.embedding for item in values]
    if any(len(v) != DIMENSIONS or not all(math.isfinite(n) for n in v) for v in vectors):
        raise ValueError("Invalid embedding for the passage index.")
    return vectors


def passages(report):
    digest = RECORDING.fullmatch(report["recording"])[1]
    count = 0
    for segment in report["segments"]:
        for phrase in segment["phrases"]:
            yield {"id": f"{digest}-{count}", "recording": report["recording"], "topics": segment["topics"], **phrase}
            count += 1


def index_report(report, openai, search):
    docs = list(passages(report))
    for offset in range(0, len(docs), BATCH_SIZE):
        group = docs[offset:offset + BATCH_SIZE]
        vectors = embeddings(openai, [d["text"] for d in group])
        response = search.upload_documents([dict(d, vector=v) for d, v in zip(group, vectors)])
        if {r.key for r in response if r.succeeded} != {d["id"] for d in group}:
            raise RuntimeError("Search did not accept every passage. Rerun the worker.")


def process(blob, properties, insights, content, openai, search, reindex=False):
    name = properties.name
    match = RECORDING.fullmatch(name)
    if not match:
        raise ValueError("Recordings must use their SHA-256 content hash and a .wav suffix.")
    path = f"v1/{match[1]}"
    marker = insights.get_blob_client(path + ".indexed")
    if not reindex and marker.exists():
        return
    saved = insights.get_blob_client(path + ".json")
    try:
        report = json.loads(saved.download_blob().readall())
    except ResourceNotFoundError:
        if not 1 <= properties.size <= MAX_BYTES:
            raise ValueError("Recording exceeds the 16 MiB per-item limit.")
        audio = blob.download_blob(etag=properties.etag, match_condition=MatchConditions.IfNotModified).readall()
        if sha256(audio).hexdigest() != match[1]:
            raise ValueError("Recording bytes do not match the content-addressed name.")
        report = analyze(content, name, audio)
        try:
            saved.upload_blob(json.dumps(report, ensure_ascii=False, allow_nan=False).encode("utf-8"),
                              overwrite=False, content_settings=ContentSettings(content_type="application/json"))
        except ResourceExistsError:
            report = json.loads(saved.download_blob().readall())
    if report.get("schema") != 1 or report.get("recording") != name or report.get("analyzer") != ANALYZER:
        raise ValueError("A different source or definition occupies this report key.")
    index_report(report, openai, search)
    try:
        marker.upload_blob(b"1", overwrite=False)
    except ResourceExistsError:
        pass


def query(text, openai, search):
    if not 1 <= len(text.strip()) <= 2000:
        raise ValueError("Supply a search query of 1 to 2000 characters.")
    vector = VectorizedQuery(vector=embeddings(openai, [text])[0], fields="vector", k_nearest_neighbors=10)
    hits = search.search(search_text=text, vector_queries=[vector], top=5,
                         select=["recording", "startMs", "endMs", "speaker", "text", "topics"])
    return [{key: hit[key] for key in ("recording", "startMs", "endMs", "speaker", "text", "topics")} for hit in hits]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    sub.add_parser("prepare")
    batch = sub.add_parser("batch")
    batch.add_argument("--reindex", action="store_true", help="Rebuild passages from saved reports")
    lookup = sub.add_parser("query")
    lookup.add_argument("text")
    args = parser.parse_args()
    client_id = os.getenv("AZURE_CLIENT_ID")
    identity = ManagedIdentityCredential(client_id=client_id) if client_id else DefaultAzureCredential()
    with identity:
        if args.action == "prepare":
            with SearchIndexClient(os.environ["SEARCH_ENDPOINT"], identity) as index_client:
                prepare(index_client)
            return
        provider = get_bearer_token_provider(identity, "https://cognitiveservices.azure.com/.default")
        with OpenAI(base_url=os.environ["OPENAI_ENDPOINT"], api_key=provider) as openai, SearchClient(
            os.environ["SEARCH_ENDPOINT"], INDEX, identity
        ) as search:
            if args.action == "query":
                print(json.dumps(query(args.text, openai, search), ensure_ascii=False))
                return
            with BlobServiceClient(os.environ["STORAGE_ENDPOINT"], identity) as storage, ContentUnderstandingClient(
                os.environ["CONTENT_ENDPOINT"], identity
            ) as content:
                recordings = storage.get_container_client("recordings")
                insights = storage.get_container_client("insights")
                failures = 0
                for obj in recordings.list_blobs():
                    try:
                        process(recordings.get_blob_client(obj.name), obj, insights, content, openai, search, args.reindex)
                    except Exception as exc:
                        LOG.error("Call processing failed for %s (%s)", sha256(obj.name.encode()).hexdigest(), type(exc).__name__)
                        failures += 1
                if failures:
                    raise RuntimeError(f"{failures} call(s) require review or retry.")


if __name__ == "__main__":
    main()
