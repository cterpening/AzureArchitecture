import logging
import os
import time
from functools import cache

import azure.functions as func
from azure.cosmos import CosmosClient
from azure.data.tables import TableClient
from azure.identity import ManagedIdentityCredential

from replication import replicate, sweep

app = func.FunctionApp()


@cache
def credential():
    return ManagedIdentityCredential()


@cache
def tables():
    endpoints = [os.environ["PRIMARY_TABLE_ENDPOINT"], os.environ["SECONDARY_TABLE_ENDPOINT"]]
    if endpoints[0].rstrip("/").lower() == endpoints[1].rstrip("/").lower():
        raise ValueError("The two archive accounts must be different.")
    return [TableClient(url, table_name="Archive", credential=credential()) for url in endpoints]


@cache
def database():
    client = CosmosClient(os.environ["COSMOS__accountEndpoint"], credential())
    return client.get_database_client(os.environ["DATABASE"])


# Each deployed Function app indexes only its own trigger and uses its own system identity.
role = os.environ["ARCHIVE_ROLE"]
if role == "replica":
    @app.function_name(name="replica")
    @app.retry(strategy="exponential_backoff", max_retry_count="-1", minimum_interval="00:00:02",
               maximum_interval="00:01:00")
    @app.cosmos_db_trigger(arg_name="changes", database_name="%DATABASE%", container_name="archive-hot",
                           connection="COSMOS", lease_container_name="archive-leases",
                           create_lease_container_if_not_exists=False, start_from_beginning=True,
                           max_items_per_invocation=25)
    def replica(changes: func.DocumentList):
        replicate((dict(change) for change in changes), tables())

elif role == "purger":
    @app.function_name(name="purger")
    @app.timer_trigger(arg_name="tick", schedule="0 */5 * * * *", use_monitor=True, run_on_startup=False)
    def purger(tick: func.TimerRequest):
        db = database()
        scanned, removed = sweep(db.get_container_client("archive-hot"), db.get_container_client("archive-scan"),
                                 tables(), int(time.time()))
        logging.info("Archive expiry scanned %s records and removed %s verified copies.", scanned, removed)
else:
    raise ValueError("Set ARCHIVE_ROLE to replica or purger.")
