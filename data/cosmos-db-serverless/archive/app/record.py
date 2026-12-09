"""Create a unique hot record or conditionally update an existing revision using Entra ID."""
import argparse
import json
import os
from pathlib import Path
import time
from uuid import uuid4

from azure.core import MatchConditions
from azure.cosmos import CosmosClient
from azure.identity import DefaultAzureCredential
from replication import entity


def write(source, tenant, item, payload, expires_at, deleted, expected_revision):
    document = {"id": item, "tenantId": tenant, "scanKey": tenant + ":" + item, "payload": payload,
                "expiresAt": expires_at, "deleted": deleted, "revision": expected_revision + 1}
    entity(document)
    if expected_revision == 0:
        return source.create_item(document)
    current = source.read_item(item, partition_key=tenant)
    if current["revision"] != expected_revision:
        raise ValueError("Source revision changed. Read the current version before retrying.")
    return source.replace_item(item, document, etag=current["_etag"], match_condition=MatchConditions.IfNotModified)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("tenant")
    parser.add_argument("json_file", type=Path)
    parser.add_argument("--retain-days", type=int, default=30)
    parser.add_argument("--item", help="Existing record ID to update.")
    parser.add_argument("--expected-revision", type=int)
    parser.add_argument("--tombstone", action="store_true")
    args = parser.parse_args()
    if not 1 <= args.retain_days <= 3650:
        parser.error("Choose a retention period of 1–3650 days.")
    if args.item is not None and (args.expected_revision is None or args.expected_revision < 1):
        parser.error("Updates require an existing ID and a positive expected revision.")
    if args.item is None and (args.expected_revision is not None or args.tombstone):
        parser.error("New records receive a fresh ID. Use an existing ID to mark a business deletion.")
    payload = json.loads(args.json_file.read_text(encoding="utf-8"))
    with DefaultAzureCredential() as credential, CosmosClient(os.environ["COSMOS_ENDPOINT"], credential) as client:
        source = client.get_database_client(os.environ["DATABASE"]).get_container_client("archive-hot")
        result = write(source, args.tenant, args.item or uuid4().hex, payload,
                       int(time.time()) + args.retain_days * 86400, args.tombstone, args.expected_revision or 0)
        print(f"Committed {result['id']} revision {result['revision']}.")


if __name__ == "__main__":
    main()
