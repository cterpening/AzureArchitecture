import azure.functions as func
from azure.cosmos.exceptions import CosmosResourceExistsError

from cache import refresh
from services import cache, database

app = func.FunctionApp()


def record_failure(record):
    try:
        database().get_container_client("failures").create_item(record)
    except CosmosResourceExistsError:
        pass  # A retry of this version must preserve the original repair record.


@app.function_name(name="refresh_cache")
@app.retry(strategy="exponential_backoff", max_retry_count="-1", minimum_interval="00:00:02",
           maximum_interval="00:01:00")
@app.cosmos_db_trigger(arg_name="changes", database_name="catalog", container_name="items",
                       connection="COSMOS", lease_container_name="leases", start_from_beginning=True,
                       create_lease_container_if_not_exists=False, max_items_per_invocation=50)
def refresh_cache(changes: func.DocumentList):
    for change in changes:
        refresh(cache, dict(change), record_failure)
