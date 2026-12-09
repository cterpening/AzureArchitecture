"""Timer-driven ingestion using the explicitly promoted model version."""
import logging
import os

import azure.functions as func
from azure.ai.documentintelligence import DocumentIntelligenceAdministrationClient, DocumentIntelligenceClient
from azure.identity import ManagedIdentityCredential
from azure.storage.blob import BlobServiceClient
from workflow import API, scan


app = func.FunctionApp()


@app.timer_trigger(schedule="0 */15 * * * *", arg_name="timer", run_on_startup=False)
def extract_transfers(timer: func.TimerRequest):
    with ManagedIdentityCredential() as auth, BlobServiceClient(os.environ["BLOB_ENDPOINT"], auth) as blobs, DocumentIntelligenceClient(
        os.environ["DOCUMENT_ENDPOINT"], auth, api_version=API
    ) as client, DocumentIntelligenceAdministrationClient(os.environ["DOCUMENT_ENDPOINT"], auth, api_version=API) as admin:
        logging.info("Processed %d new input versions.", scan(admin, client, blobs, os.environ["MODEL_ID"]))
