"""Create the sample catalog item once in the private Cosmos container using the operator's Azure CLI identity."""
import argparse
from http.client import HTTPSConnection
import json
import subprocess
from urllib.parse import quote, urlparse
from email.utils import formatdate


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("endpoint", help="The HTTPS public Azure Cosmos endpoint from this deployment's outputs.")
    parser.add_argument("--title", default="Enterprise catalog")
    args = parser.parse_args()
    endpoint = urlparse(args.endpoint)
    if endpoint.scheme != "https" or not endpoint.hostname or not endpoint.hostname.endswith(".documents.azure.com") or endpoint.username or endpoint.port or endpoint.path not in ["", "/"] or endpoint.query or endpoint.fragment:
        parser.error("Use the account's HTTPS documents.azure.com endpoint.")
    token = subprocess.check_output(["az", "account", "get-access-token", "--resource", "https://cosmos.azure.com",
                                     "--query", "accessToken", "-o", "tsv"], text=True).strip()
    path = "/dbs/catalog/colls/items/docs"
    record = {"id": "featured", "partition": "catalog", "title": args.title}
    headers = {
        "Authorization": quote("type=aad&ver=1.0&sig=" + token, safe=""), "Content-Type": "application/json",
        "x-ms-version": "2018-12-31", "x-ms-date": formatdate(usegmt=True), "x-ms-documentdb-partitionkey": '["catalog"]'}
    conn = HTTPSConnection(endpoint.hostname, timeout=15)
    try:
        conn.request("POST", path, body=json.dumps(record).encode(), headers=headers)
        response = conn.getresponse()
        if response.status == 201:
            print("Created featured catalog item.")
        elif response.status == 409:
            print("Featured catalog item already exists.")
        else:
            raise SystemExit(f"Cosmos returned HTTP {response.status}.")
    finally:
        conn.close()


if __name__ == "__main__":
    main()
