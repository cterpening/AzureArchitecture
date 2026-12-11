import os
from functools import lru_cache

import azure.functions as func
from azure.cosmos import CosmosClient
from azure.identity import ManagedIdentityCredential
from azure.storage.blob import BlobServiceClient

from intake import Intake
from processing import BlobSource, CosmosIndex, Understanding, process, queue_events

app = func.FunctionApp()


@lru_cache
def services():
    identity = ManagedIdentityCredential()
    storage = BlobServiceClient(os.environ["CONTENT_BLOB_URL"], credential=identity)
    blobs = BlobSource(storage)
    cosmos = CosmosClient(os.environ["CONTENT_COSMOS_URL"], credential=identity)
    catalog = CosmosIndex(cosmos.get_database_client("content").get_container_client("catalog"))
    ai = Understanding(os.environ["CONTENT_FOUNDRY_URL"],
                       lambda: identity.get_token("https://cognitiveservices.azure.com/.default").token)
    intake = None
    if deployment := os.getenv("CONTENT_MAPPING_DEPLOYMENT"):
        intake = Intake(storage, os.environ["CONTENT_OPENAI_URL"], deployment,
                        lambda: identity.get_token("https://cognitiveservices.azure.com/.default").token)
    return blobs, catalog, ai, intake


@app.queue_trigger(arg_name="message", queue_name="content-events", connection="AzureWebJobsStorage")
def classify(message: func.QueueMessage):
    for event in queue_events(message.get_body()):
        process(event, os.environ["CONTENT_BLOB_URL"], os.environ["CONTENT_TOPIC"], *services())
