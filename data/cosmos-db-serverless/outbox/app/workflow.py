"""Contact commands, durable outbox events and a versioned subscription projection."""
import json
import re

from azure.core import MatchConditions
from azure.cosmos.exceptions import (
    CosmosBatchOperationError, CosmosHttpResponseError, CosmosResourceNotFoundError,
)
from azure.servicebus import ServiceBusMessage

EVENT_TTL = 30 * 86400
MAX_VERSION = 2_147_483_647


class Conflict(ValueError):
    """Another command already occupies this aggregate version."""


def validate(contact, version, name):
    if not isinstance(contact, str) or not re.fullmatch(r"[a-zA-Z0-9_-]{1,64}", contact):
        raise ValueError("Use a contact ID of 1–64 ASCII letters, digits, hyphens or underscores.")
    if type(version) is not int or not 1 <= version <= MAX_VERSION:
        raise ValueError("The contact version is out of range.")
    if not isinstance(name, str) or not name.strip() or len(name) > 120:
        raise ValueError("Supply a nonblank name of at most 120 characters.")


def event_for(contact, version, name):
    validate(contact, version, name)
    return {"id": f"event-{version}", "contactId": contact, "version": version, "name": name,
            "kind": "ContactCreated" if version == 1 else "ContactNameUpdated"}


def read(container, item, contact):
    try:
        return container.read_item(item, partition_key=contact)
    except CosmosResourceNotFoundError:
        return None


def reconcile(source, event):
    stored = read(source, event["id"], event["contactId"])
    if stored is None or any(stored.get(key) != value for key, value in event.items()):
        raise Conflict("The expected version is stale or its event differs or expired.")
    return event


def commit(source, contact, expected_version, name):
    if type(expected_version) is not int:
        raise ValueError("Expected version must be an integer.")
    event = event_for(contact, expected_version + 1, name)
    state = {"id": "contact", "contactId": contact, "kind": "Contact",
             "version": event["version"], "name": name}
    if expected_version == 0:
        write = ("create", (state,))
    else:
        prior = read(source, "contact", contact)
        if not prior or prior["version"] != expected_version:
            return reconcile(source, event)
        write = ("replace", ("contact", state), {"if_match_etag": prior["_etag"]})
    try:
        source.execute_item_batch([write, ("create", ({**event, "ttl": EVENT_TTL},))], partition_key=contact)
    except CosmosBatchOperationError as exc:
        if exc.status_code not in (409, 412):
            raise
        return reconcile(source, event)
    return event


def wire_event(record):
    event = event_for(record["contactId"], record["version"], record["name"])
    if any(record.get(key) != value for key, value in event.items()):
        raise ValueError("Stored event type, identity or version is inconsistent.")
    return event


def relay(changes, sender):
    for record in changes:
        if record["kind"] == "Contact":
            continue
        event = wire_event(record)
        sender.send_messages(ServiceBusMessage(
            json.dumps(event, ensure_ascii=False).encode("utf-8"),
            message_id=f"{event['contactId']}:{event['version']}", session_id=event["contactId"],
            subject=event["kind"], content_type="application/json",
        ))


def project(views, record):
    event = wire_event(record)
    contact, version = event["contactId"], event["version"]
    item = {"id": "view", "contactId": contact, "version": version, "name": event["name"]}
    current = read(views, "view", contact)
    previous = current["version"] if current else 0
    if version <= previous:
        if version == previous and current["name"] != event["name"]:
            raise Conflict("Conflicting message for an applied version.")
        return
    if version != previous + 1:
        raise Conflict("Missing an earlier event. Replay the missing version first.")
    try:
        if current is None:
            views.create_item(item)
        else:
            views.replace_item(item="view", body=item, etag=current["_etag"],
                               match_condition=MatchConditions.IfNotModified)
    except CosmosHttpResponseError as exc:
        if exc.status_code not in (409, 412):
            raise
        # A concurrent receiver or operator replay may have committed the same version.
        winner = read(views, "view", contact)
        if not winner or winner["version"] < version or (winner["version"] == version and winner["name"] != item["name"]):
            raise
