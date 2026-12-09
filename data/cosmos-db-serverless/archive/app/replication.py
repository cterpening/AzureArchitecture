"""Replicate retained revisions to two Azure Tables and purge only confirmed expired copies."""
import json
import re
from azure.core import MatchConditions
from azure.core.exceptions import ResourceNotFoundError
from azure.cosmos.exceptions import CosmosHttpResponseError, CosmosResourceNotFoundError
from azure.data.tables import UpdateMode

FIELDS = ("id", "tenantId", "revision", "expiresAt", "deleted", "payload")


def entity(document):
    metadata = {"scanKey", "_rid", "_etag", "_ts", "_attachments", "_self", "_lsn"}
    if document.keys() - set(FIELDS) - metadata:
        raise ValueError("Put application fields inside payload so the archive preserves them.")
    source = {name: document[name] for name in FIELDS}
    for key in ("id", "tenantId"):
        if not isinstance(source[key], str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,100}", source[key]):
            raise ValueError("Invalid archive tenant or item key.")
    if document["scanKey"] != source["tenantId"] + ":" + source["id"]:
        raise ValueError("scanKey must be tenantId:id.")
    if type(source["revision"]) is not int or not 1 <= source["revision"] <= 2_147_483_647:
        raise ValueError("The archive revision must be a positive 32-bit integer.")
    if type(source["expiresAt"]) is not int or source["expiresAt"] < 1:
        raise ValueError("expiresAt must be a positive Unix timestamp in seconds.")
    if type(source["deleted"]) is not bool or not isinstance(source["payload"], dict):
        raise ValueError("Supply a boolean deletion marker and a JSON object as the payload.")
    body = json.dumps(source, sort_keys=True, ensure_ascii=False, allow_nan=False,
                      separators=(",", ":")).encode("utf-8")
    if len(body) > 60 * 1024:
        raise ValueError("The archived JSON exceeds the 60 KiB binary-property limit for this starter.")
    return {"PartitionKey": source["tenantId"], "RowKey": source["id"],
            "Revision": source["revision"], "Document": body}


def stored(table, row):
    try:
        return table.get_entity(row["PartitionKey"], row["RowKey"])
    except ResourceNotFoundError:
        return None


def copy(table, row):
    prior = stored(table, row)
    if prior is None:
        table.create_entity(row)
    elif prior["Revision"] < row["Revision"]:
        table.update_entity(row, mode=UpdateMode.REPLACE, etag=prior.metadata["etag"],
                            match_condition=MatchConditions.IfNotModified)
    elif prior["Revision"] == row["Revision"] and prior["Document"] != row["Document"]:
        raise ValueError("Conflicting archive contents for the same source revision.")
    # An older replay or an already-archived revision needs no write.


def replicate(changes, tables):
    if len(tables) != 2:
        raise ValueError("Two archive destinations are required.")
    for document in changes:
        row = entity(document)
        for table in tables:
            copy(table, row)


def purge(source, document, tables, cutoff):
    if len(tables) != 2:
        raise ValueError("Two archive destinations are required.")
    if document["expiresAt"] > cutoff:
        return False
    row = entity(document)
    for table in tables:
        archived = stored(table, row)
        if not archived or archived["Revision"] != row["Revision"] or archived["Document"] != row["Document"]:
            return False
    try:
        source.delete_item(document["id"], partition_key=document["tenantId"], etag=document["_etag"],
                           match_condition=MatchConditions.IfNotModified)
    except CosmosHttpResponseError as exc:
        if exc.status_code not in (404, 412):
            raise
        return False
    return True


def sweep(source, checkpoints, tables, now, limit=100):
    """Use a keyset cursor so an unreplicated row cannot starve the tail of a scan."""
    try:
        current = checkpoints.read_item("purge", partition_key="purge")
    except CosmosResourceNotFoundError:
        current = None
    cursor = current["after"] if current else ""
    cutoff = current["cutoff"] if cursor else now
    rows = list(source.query_items(
        query="SELECT * FROM c WHERE c.scanKey > @after AND c.expiresAt <= @cutoff ORDER BY c.scanKey OFFSET 0 LIMIT @limit",
        parameters=[{"name": "@after", "value": cursor}, {"name": "@cutoff", "value": cutoff},
                    {"name": "@limit", "value": limit}], enable_cross_partition_query=True))
    removed = sum(purge(source, row, tables, cutoff) for row in rows)
    checkpoint = {"id": "purge", "after": rows[-1]["scanKey"] if len(rows) == limit else "", "cutoff": cutoff}
    if current is None:
        checkpoints.create_item(checkpoint)
    else:
        checkpoints.replace_item("purge", checkpoint, etag=current["_etag"], match_condition=MatchConditions.IfNotModified)
    return len(rows), removed
