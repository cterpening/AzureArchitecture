"""Durable state transitions for the two-agent replenishment pilot."""

from azure.core import MatchConditions
from azure.cosmos import exceptions


class Conflict(ValueError):
    pass


def public(document):
    return {key: value for key, value in document.items() if not key.startswith("_")}


class Journal:
    def __init__(self, container):
        self.container = container

    def get(self, key):
        return self.container.read_item(key, partition_key=key)

    def submit(self, key, requester, message):
        item = {
            "id": key,
            "requestId": key,
            "requester": requester,
            "message": message,
            "stage": "submitted",
        }
        try:
            return self.container.create_item(item)
        except exceptions.CosmosResourceExistsError:
            previous = self.get(key)
            if (previous["requester"], previous["message"]) != (requester, message):
                raise Conflict("Request ID already belongs to a different submission.")
            return previous

    def transition(self, current, stage, **updates):
        body = dict(public(current), stage=stage, **updates)
        try:
            return self.container.replace_item(
                current["id"],
                body,
                etag=current["_etag"],
                match_condition=MatchConditions.IfNotModified,
            )
        except exceptions.CosmosAccessConditionFailedError:
            return self.get(current["id"])

    def decide(self, key, approver, decision):
        if decision not in {"approve", "deny"}:
            raise ValueError("Unknown approval decision.")
        current = self.get(key)
        if current["requester"] == approver:
            raise PermissionError("A separate approver is required.")
        if current["stage"] == "awaiting_approval":
            current = self.transition(
                current,
                "approved" if decision == "approve" else "denied",
                approver=approver,
                decision=decision,
            )
        if (current.get("approver"), current.get("decision")) != (approver, decision):
            raise Conflict("This request cannot accept the proposed decision.")
        return current

    def issue(self, key, send_order):
        current = self.get(key)
        if current["stage"] == "issued":
            return current
        if current["stage"] != "approved":
            raise Conflict("Issuing an order requires a recorded approval.")
        order = {
            "id": key,
            "sku": current["plan"]["sku"],
            "quantity": current["plan"]["quantity"],
            "totalCents": current["review"]["totalCents"],
        }
        receipt = send_order(order)
        if receipt != order:
            raise Conflict(
                "Stockroom acknowledgement does not match the approved order."
            )
        result = self.transition(current, "issued", receipt=receipt)
        if result.get("receipt") != order:
            raise Conflict("Order receipt could not be reconciled.")
        return result


def accept_order(container, order):
    """The stockroom's independent ledger makes a lost HTTP acknowledgement safe to retry."""
    body = dict(order, requestId=order["id"])
    try:
        saved = container.create_item(body)
    except exceptions.CosmosResourceExistsError:
        saved = container.read_item(order["id"], partition_key=order["id"])
    if public(saved) != body:
        raise Conflict("Idempotency key reused with different order content.")
    return {key: saved[key] for key in order}
