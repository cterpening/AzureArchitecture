"""Run with the worker identity from a host that reaches the private endpoints."""
from datetime import datetime, timezone

from azure.core import MatchConditions
from azure.cosmos.exceptions import CosmosAccessConditionFailedError

from cache import apply
from services import cache, database


def replay(failures, items, redis):
    pending = failures.query_items("SELECT * FROM c WHERE c.resolved = false",
                                   enable_cross_partition_query=True)
    for record in pending:
        source = items.read_item(record["sourceId"], partition_key=record["tenantId"])
        if source["version"] < record["version"]:
            raise RuntimeError("Source read is behind the failed change")
        apply(redis, source, fill=True)
        try:
            failures.patch_item(record["id"], partition_key=record["tenantId"], etag=record["_etag"],
                                match_condition=MatchConditions.IfNotModified,
                                patch_operations=[{"op": "set", "path": "/resolved", "value": True},
                                                  {"op": "set", "path": "/resolvedAt",
                                                   "value": datetime.now(timezone.utc).isoformat()}])
        except CosmosAccessConditionFailedError:
            pass  # A concurrent repair already updated the record.


if __name__ == "__main__":
    db = database()
    replay(db.get_container_client("failures"), db.get_container_client("items"), cache())
