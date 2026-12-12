"""Decode a reviewed Precisely JSON layout and its disposable Db2 transaction outbox."""
import json
import re


def pointer(document, path):
    if not isinstance(path, str) or not path.startswith("/"):
        raise ValueError("Expected a nonempty JSON pointer.")
    value = document
    for component in path[1:].split("/"):
        if re.search(r"~(?![01])", component):
            raise ValueError("Invalid JSON pointer escape.")
        token = component.replace("~1", "/").replace("~0", "~")
        if isinstance(value, list) and re.fullmatch("0|[1-9][0-9]*", token):
            value = value[int(token)]
        elif isinstance(value, dict):
            value = value[token]
        else:
            raise ValueError("JSON pointer did not resolve.")
    return value


def transaction(row):
    event, sequence, body = (row[key] for key in ("UOW_ID", "SEQ_NO", "CHANGE_BODY"))
    if not isinstance(event, str) or not re.fullmatch("[A-Z0-9_-]{1,32}", event):
        raise ValueError("Invalid Db2 transaction identity.")
    if type(sequence) is not int or not 1 <= sequence <= 2147483647:
        raise ValueError("Invalid source transaction sequence.")
    operations = json.loads(body)
    if not isinstance(operations, list) or not operations:
        raise ValueError("Expected changes for one committed transaction.")
    result = []
    for change in operations:
        if set(change) != {"op", "id", "before", "after"}:
            raise ValueError("Unexpected account change.")
        kind, key, before, after = (change[k] for k in ("op", "id", "before", "after"))
        if not isinstance(key, str) or not re.fullmatch("[A-Z0-9]{1,12}", key):
            raise ValueError("Invalid source account key.")
        if kind not in ("I", "U", "D") or (before is None) != (kind == "I") or (after is None) != (kind == "D"):
            raise ValueError("Invalid operation or missing before/after image.")
        if any(type(value) is not int or not -2147483648 <= value <= 2147483647 for value in (before, after) if value is not None):
            raise ValueError("Account cents must be Db2 INTEGER values.")
        result.append((kind, key, before, after))
    return event, sequence, result


def decoder(layout):
    required = {"aliasPointer", "operationPointer", "insertValue", "afterPointer"}
    if set(layout) != required or any(not isinstance(value, str) or not value for value in layout.values()):
        raise ValueError("Expected three reviewed native field pointers and an INSERT operation value.")

    def parse(message):
        if pointer(message, layout["aliasPointer"]) != "PILOT_OUTBOX":
            raise ValueError("Unexpected source table alias.")
        if pointer(message, layout["operationPointer"]) != layout["insertValue"]:
            raise ValueError("Expected an insert into the immutable source outbox.")
        return transaction(pointer(message, layout["afterPointer"]))
    return parse
