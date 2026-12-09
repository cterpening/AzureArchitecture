"""Join file content and Blob properties to Table Storage metadata in one Search index."""
import argparse
from datetime import timedelta
from hashlib import sha256
import json
from pathlib import Path
import time
from urllib.parse import unquote, urlsplit

from azure.core.exceptions import HttpResponseError, ResourceExistsError, ResourceNotFoundError
from azure.data.tables import TableClient
from azure.identity import DefaultAzureCredential
from azure.search.documents import SearchClient
from azure.search.documents.indexes import SearchIndexClient, SearchIndexerClient, models as m
from azure.storage.blob import ContainerClient, ContentSettings


INDEX = "document-metadata-v1"
BLOBS = "metadata-documents"
TABLE = "DocumentMetadata"
BLOB_INDEXER = INDEX + "-files"
TABLE_INDEXER = INDEX + "-properties"
API = "2026-10-01"
SAMPLES = [
    ("handoff.txt", "Taylor", "Report", "high", "The harbor receiver uses the orange channel during a handoff."),
    ("maintenance.txt", "Robin", "Memo", "low", "The harbor pump is checked each week."),
]


def index_definition():
    return m.SearchIndex(name=INDEX, fields=[
        m.SearchField(name="id", type="Edm.String", key=True),
        m.SearchField(name="sourceUrl", type="Edm.String", filterable=True),
        m.SearchField(name="filename", type="Edm.String", searchable=True),
        m.SearchField(name="author", type="Edm.String", searchable=True, filterable=True),
        m.SearchField(name="content", type="Edm.String", searchable=True),
        m.SearchField(name="documentType", type="Edm.String", searchable=True, filterable=True, facetable=True),
        m.SearchField(name="businessImpact", type="Edm.String", searchable=True, filterable=True, facetable=True),
    ])


def pipelines(storage_id):
    def mapped(source, target, transform=None):
        return m.FieldMapping(source_field_name=source, target_field_name=target, mapping_function=transform)

    encode = m.FieldMappingFunction(name="base64Encode", parameters={"useHttpServerUtilityUrlTokenEncode": True})
    for name, kind, container, path, mappings in [
        (BLOB_INDEXER, "azureblob", BLOBS, "metadata_storage_path", [
            mapped("metadata_storage_path", "sourceUrl"), mapped("metadata_storage_name", "filename"),
            mapped("author", "author"), mapped("content", "content")]),
        (TABLE_INDEXER, "azuretable", TABLE, "BlobUri", [
            mapped("DocType", "documentType"), mapped("Impact", "businessImpact")]),
    ]:
        source = m.SearchIndexerDataSourceConnection(
            name=name + "-source", type=kind, connection_string="ResourceId=" + storage_id,
            container=m.SearchIndexerDataContainer(name=container))
        indexer = m.SearchIndexer(name=name, data_source_name=source.name, target_index_name=INDEX,
                                  field_mappings=[mapped(path, "id", encode), *mappings],
                                  schedule=m.IndexingSchedule(interval=timedelta(hours=1)))
        yield source, indexer


def install_one(definition, get, create):
    # A dedicated definition is created once. A retry cannot replace someone else's index or data source.
    serialized = json.dumps(definition.as_dict(), sort_keys=True, separators=(",", ":"), default=str)
    owner = "document-metadata-v1 " + sha256(serialized.encode()).hexdigest()
    definition.description = owner
    try:
        existing = get(definition.name)
    except ResourceNotFoundError:
        try:
            create(definition)
            return
        except HttpResponseError as conflict:
            if conflict.status_code not in (400, 409, 412):
                raise
            try:
                existing = get(definition.name)
            except ResourceNotFoundError:
                raise conflict
    if existing.description != owner:
        raise ValueError(f"{definition.name} belongs to a different definition. Inspect it before proceeding.")


def install(indexes, indexers, storage_id):
    install_one(index_definition(), indexes.get_index, indexes.create_index)
    for source, indexer in pipelines(storage_id):
        install_one(source, indexers.get_data_source_connection, indexers.create_data_source_connection)
        install_one(indexer, indexers.get_indexer, indexers.create_indexer)


def seed(container, table):
    for name, author, doc_type, impact, passage in SAMPLES:
        blob = container.get_blob_client(name)
        data = passage.encode()
        try:
            blob.upload_blob(data, metadata={"author": author}, overwrite=False,
                             content_settings=ContentSettings(content_type="text/plain; charset=utf-8"))
        except ResourceExistsError:
            if blob.get_blob_properties().metadata.get("author") != author or blob.download_blob().readall() != data:
                raise ValueError(f"Conflicting source already exists: {name}")
        entity = {"PartitionKey": "sample", "RowKey": sha256(name.encode()).hexdigest(),
                  "BlobUri": blob.url, "DocType": doc_type, "Impact": impact}
        try:
            table.create_entity(entity)
        except ResourceExistsError:
            existing = table.get_entity(entity["PartitionKey"], entity["RowKey"])
            if any(existing.get(k) != v for k, v in entity.items()):
                raise ValueError(f"Conflicting metadata already exists: {name}")


def run_indexer(client, name, timeout=900, pause=5):
    previous = client.get_indexer_status(name).last_result
    start = previous.start_time if previous else None
    joined = False
    try:
        client.run_indexer(name)
    except HttpResponseError as conflict:
        if conflict.status_code != 409:
            raise
        joined = True
    deadline = time.monotonic() + timeout
    while True:
        latest = client.get_indexer_status(name).last_result
        fresh = latest and latest.start_time is not None and (start is None or latest.start_time > start or
                            (joined and previous.status == "inProgress" and latest.start_time == start))
        if fresh and latest.status != "inProgress":
            if latest.status != "success" or latest.failed_item_count:
                raise RuntimeError(f"Indexer {name} failed. Inspect the execution history.")
            return latest.item_count
        if time.monotonic() >= deadline:
            raise TimeoutError(f"A new successful execution has not completed for {name}.")
        time.sleep(min(pause, max(0, deadline - time.monotonic())))


def query(client, text, blob_endpoint, impact=None, doc_type=None):
    if not 1 <= len(text.strip()) <= 2000:
        raise ValueError("Supply a search expression between 1 and 2000 characters.")
    filters = ["sourceUrl ne null", "documentType ne null", "businessImpact ne null"]
    for field, value in (("businessImpact", impact), ("documentType", doc_type)):
        if value is not None:
            if not 1 <= len(value.strip()) <= 128:
                raise ValueError("Supply a nonempty metadata filter of at most 128 characters.")
            filters.append(field + " eq '" + value.replace("'", "''") + "'")
    hits = client.search(search_text=text, search_fields=["content", "filename", "author", "documentType", "businessImpact"],
                         filter=" and ".join(filters), top=10, highlight_fields="content",
                         select=["filename", "author", "sourceUrl", "content", "documentType", "businessImpact"])
    prefix = blob_endpoint.rstrip("/") + "/" + BLOBS + "/"
    results = []
    for hit in hits:
        url = hit["sourceUrl"]
        tail = unquote(url[len(prefix):])
        if (not url.startswith(prefix) or urlsplit(url).query or urlsplit(url).fragment or
                any(part in ("", ".", "..") for part in tail.split("/")) or "\\" in tail or any(ord(c) < 32 for c in tail)):
            raise ValueError("Source citation falls outside the configured corpus.")
        passage = (hit.get("@search.highlights") or {}).get("content") or [hit["content"] or ""]
        results.append({"source": url, "file": hit["filename"], "author": hit["author"],
                        "documentType": hit["documentType"], "businessImpact": hit["businessImpact"],
                        "excerpt": passage[0][:600]})
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--settings", type=Path, required=True)
    sub = parser.add_subparsers(dest="command", required=True)
    for cmd in ("seed", "install", "sync"):
        sub.add_parser(cmd)
    find = sub.add_parser("query")
    find.add_argument("text")
    find.add_argument("--impact")
    find.add_argument("--type", dest="doc_type")
    args = parser.parse_args()
    cfg = json.loads(args.settings.read_text(encoding="utf-8-sig"))
    with DefaultAzureCredential() as auth:
        if args.command == "seed":
            with ContainerClient(cfg["blob_endpoint"], BLOBS, auth) as blobs, TableClient(cfg["table_endpoint"], TABLE, credential=auth) as table:
                seed(blobs, table)
        elif args.command == "query":
            with SearchClient(cfg["search_endpoint"], INDEX, auth, api_version=API) as search:
                print(json.dumps(query(search, args.text, cfg["blob_endpoint"], args.impact, args.doc_type), ensure_ascii=False))
        else:
            with SearchIndexerClient(cfg["search_endpoint"], auth, api_version=API) as indexers:
                if args.command == "sync":
                    print(json.dumps({name: run_indexer(indexers, name) for name in (BLOB_INDEXER, TABLE_INDEXER)}))
                else:
                    with SearchIndexClient(cfg["search_endpoint"], auth, api_version=API) as indexes:
                        install(indexes, indexers, cfg["storage_id"])


if __name__ == "__main__":
    main()
