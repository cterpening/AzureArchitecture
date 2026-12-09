"""Seed two synthetic documents in the starter's dedicated Azure AI Search service."""
import argparse
import re

from azure.core.exceptions import ResourceExistsError
from azure.identity import DefaultAzureCredential
from azure.search.documents import SearchClient
from azure.search.documents.indexes import SearchIndexClient
from azure.search.documents.indexes.models import SearchField, SearchIndex


def seed(endpoint, credential):
    schema = SearchIndex(name="documents", fields=[
        SearchField(name="id", type="Edm.String", key=True, filterable=True),
        SearchField(name="title", type="Edm.String", searchable=True),
        SearchField(name="content", type="Edm.String", searchable=True),
    ])
    catalog = SearchIndexClient(endpoint, credential)
    try:
        catalog.create_index(schema)
    except ResourceExistsError:
        fields = {field.name: field for field in catalog.get_index(schema.name).fields}
        if any(name not in fields or fields[name].type != "Edm.String" for name in ("id", "title", "content")):
            raise ValueError("The existing documents index is incompatible.")
        if not fields["id"].key or not fields["content"].searchable:
            raise ValueError("The existing index needs a string id key and a searchable content field.")
    results = SearchClient(endpoint, schema.name, credential).upload_documents([
        {"id": "foundry-demo-desk", "title": "Demo help desk", "content": "The learning lab help desk opens at 09:00 UTC."},
        {"id": "foundry-demo-review", "title": "Demo review day", "content": "Learning lab design reviews take place on Tuesdays."},
    ])
    if not all(item.succeeded for item in results):
        raise RuntimeError("One or more sample documents were rejected by Search.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--endpoint", required=True)
    args = parser.parse_args()

    if not re.fullmatch(r"https://[a-z0-9-]+\.search\.windows\.net", args.endpoint):
        parser.error("Use the public-cloud Azure AI Search HTTPS endpoint from the deployment outputs.")
    seed(args.endpoint, DefaultAzureCredential())
