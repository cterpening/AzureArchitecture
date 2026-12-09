from datetime import timedelta
from functools import lru_cache
import json
import os

import azure.durable_functions as df
import azure.functions as func
from azure.cosmos import CosmosClient
from azure.identity import ManagedIdentityCredential
from azure.storage.blob import BlobServiceClient
import requests

from workflow import Classifier, Pipeline, command


app = df.DFApp()


@lru_cache(maxsize=1)
def pipeline():
    credential = ManagedIdentityCredential()
    blobs = BlobServiceClient(os.environ["DOCUMENT_BLOB_ENDPOINT"], credential)
    cosmos = CosmosClient(os.environ["MANIFEST_ENDPOINT"], credential)
    manifests = cosmos.get_database_client("documents").get_container_client("manifests")
    classifier = Classifier(os.environ["CLASSIFIER_ENDPOINT"], credential, requests.Session())
    return Pipeline(blobs.get_container_client("incoming-documents"), manifests, classifier)


@app.service_bus_queue_trigger(arg_name="message", queue_name="classify", connection="ClassifyBus")
@app.durable_client_input(client_name="client")
async def receive_document(message: func.ServiceBusMessage, client: df.DurableOrchestrationClient):
    source = command(json.loads(message.get_body()), os.environ["CLASSIFIER_ID"])
    # Each Service Bus delivery may start an instance. The manifest key deduplicates publication.
    await client.start_new("classify_document", client_input=source)


def orchestrate(context):
    source = context.get_input()
    retry = df.RetryOptions(first_retry_interval_in_milliseconds=5000, max_number_of_attempts=3)
    operation = yield context.call_activity_with_retry("start_classification", retry, source)
    if operation:
        deadline = context.current_utc_datetime + timedelta(hours=1)
        while context.current_utc_datetime < deadline:
            task = {"source": source, "operation": operation}
            if (yield context.call_activity_with_retry("finish_classification", retry, task)):
                break
            yield context.create_timer(context.current_utc_datetime + timedelta(seconds=10))
        else:
            raise TimeoutError("Classification exceeded one hour. Inspect the failed instance before retrying.")
    return source["id"]


@app.orchestration_trigger(context_name="context")
def classify_document(context):
    return (yield from orchestrate(context))


@app.activity_trigger(input_name="source")
def start_classification(source: dict):
    return pipeline().begin(source)


@app.activity_trigger(input_name="task")
def finish_classification(task: dict):
    return pipeline().finish(task)
