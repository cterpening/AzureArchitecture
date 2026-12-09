"""Azure Functions v4 Python entry point for the PDF inbox."""
from functools import lru_cache
import os

import azure.functions as func
from azure.ai.documentintelligence import DocumentIntelligenceClient
from azure.cosmos import CosmosClient
from azure.identity import ManagedIdentityCredential
from azure.storage.blob import BlobServiceClient

from processing import ANALYSIS_API, process

app = func.FunctionApp()


@lru_cache
def services():
    identity = ManagedIdentityCredential()
    storage = BlobServiceClient(os.environ["FORMS_BLOB_URL"], credential=identity)
    analyzer = DocumentIntelligenceClient(os.environ["DI_ENDPOINT"], identity, api_version=ANALYSIS_API)
    db = CosmosClient(os.environ["FORMS_COSMOS_URL"], credential=identity)
    return storage, analyzer, db.get_database_client("forms").get_container_client("pages")


@app.blob_trigger(arg_name="attachment", path="pdf-inbox/{name}", connection="AzureWebJobsStorage")
def process_pdf(attachment: func.InputStream):
    process(attachment, *services(), os.environ["DI_MODEL"])
