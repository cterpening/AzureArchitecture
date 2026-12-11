"""Approve one pending service intake using the current Azure CLI identity and an ETag."""
import argparse
import base64
import json
from pathlib import Path
import sys

from azure.cosmos import CosmosClient
from azure.identity import AzureCliCredential

sys.path.insert(0, str(Path(__file__).parent / "app"))
from intake import approve
from processing import CosmosIndex


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cosmos", required=True)
    parser.add_argument("--id", required=True)
    parser.add_argument("--etag", required=True, help="Cosmos item _etag captured while inspecting the pending record")
    parser.add_argument("--fields", required=True, type=Path, help="JSON containing reference, issue and requestedAction")
    parser.add_argument("--comment", required=True)
    args = parser.parse_args()
    identity = AzureCliCredential()
    token = identity.get_token("https://cosmos.azure.com/.default").token
    claims = token.split(".")[1]
    operator = json.loads(base64.urlsafe_b64decode(claims + "=" * (-len(claims) % 4)))["oid"]
    catalog = CosmosClient(args.cosmos, credential=identity).get_database_client("content").get_container_client("catalog")
    row = catalog.read_item(args.id, args.id)
    if row["_etag"] != args.etag:
        raise SystemExit("The record has changed. Read the latest record before reviewing.")
    reviewed = approve(CosmosIndex(catalog), row, json.loads(args.fields.read_text()), operator, args.comment)
    print(reviewed["id"], reviewed["state"])


if __name__ == "__main__":
    main()
