import json
import os
from functools import cache

import azure.functions as func
from azure.cosmos import CosmosClient
from azure.identity import ManagedIdentityCredential
from azure.servicebus import ServiceBusClient

from workflow import project, relay

app = func.FunctionApp()


@cache
def credential():
    return ManagedIdentityCredential()


@cache
def projections():
    client = CosmosClient(os.environ["COSMOS__accountEndpoint"], credential())
    return client.get_database_client(os.environ["DATABASE"]).get_container_client("contact-views")


@app.function_name(name="relay_events")
@app.retry(strategy="exponential_backoff", max_retry_count="-1", minimum_interval="00:00:02",
           maximum_interval="00:01:00")
@app.cosmos_db_trigger(arg_name="changes", database_name="%DATABASE%", container_name="contact-events",
                       connection="COSMOS", lease_container_name="outbox-leases",
                       create_lease_container_if_not_exists=False, start_from_beginning=True,
                       max_items_per_invocation=50)
def relay_events(changes: func.DocumentList):
    with ServiceBusClient(os.environ["BUS__fullyQualifiedNamespace"], credential()) as bus:
        with bus.get_topic_sender(topic_name="contact-events") as sender:
            relay((dict(change) for change in changes), sender)


@app.function_name(name="consume_contact")
@app.service_bus_topic_trigger(arg_name="message", connection="BUS", topic_name="contact-events",
                               subscription_name="contact-view", is_sessions_enabled=True)
def consume_contact(message: func.ServiceBusMessage):
    project(projections(), json.loads(message.get_body()))
