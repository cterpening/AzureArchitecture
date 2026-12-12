"""Verify the publisher acknowledgment and native restart log for one pilot subscriber."""
import argparse
from datetime import datetime, timezone
from hashlib import sha256
import json
from pathlib import Path
import re
import subprocess

if __package__:
    from .message import pointer
else:
    from message import pointer


def bookmark(value):
    if type(value) not in (str, int) or not str(value).strip():
        raise ValueError("An opaque, scalar native checkpoint is required.")
    return str(value).strip()


def display(args):
    if not re.fullmatch(r"[a-zA-Z0-9.-]+", args.host) or not re.fullmatch(r"[a-zA-Z0-9_-]+", args.publisher):
        raise ValueError("Invalid publisher address.")
    if not (1 <= args.port <= 65535) or not args.identity.is_file():
        raise ValueError("Expected a valid service port and private identity file.")
    command = ["sqdmon", "display", "//" + args.host + "/" + args.publisher, "--tls",
               "--format=JSON", "--service=" + str(args.port), "--identity=" + str(args.identity)]
    raw = subprocess.run(command, capture_output=True, check=True, timeout=60).stdout
    document = json.loads(raw)
    if pointer(document, args.subscriber_pointer) != args.subscriber:
        raise ValueError("Publisher display does not describe the requested subscriber.")
    return raw, bookmark(pointer(document, args.position_pointer))


def restart(raw, expression):
    matches = list(re.finditer(expression, raw.decode("utf-8"), re.MULTILINE))
    if len(matches) != 1 or not {"position", "subscriber"} <= matches[0].groupdict().keys():
        raise ValueError("Select exactly one native restart acknowledgment with named subscriber and position groups.")
    return matches[0]["subscriber"], bookmark(matches[0]["position"])


def read_observation(directory):
    record = json.loads((directory / "observed.json").read_text(encoding="utf-8"))
    raw = (directory / "native.bin").read_bytes()
    if sha256(raw).hexdigest() != record["sha256"]:
        raise ValueError("Original vendor evidence changed.")
    if record["phase"] == "restart":
        subscriber, position = restart(raw, record["selector"])
    else:
        _, _, _, subscriber_pointer, position_pointer = record["selector"]
        document = json.loads(raw)
        subscriber = pointer(document, subscriber_pointer)
        position = bookmark(pointer(document, position_pointer))
    if (subscriber, position) != (record["subscriber"], record["position"]):
        raise ValueError("Decoded bookmark differs from retained native evidence.")
    return record


def compare(records):
    if [record["phase"] for record in records] != ["drained", "restart", "advanced"]:
        raise ValueError("Expected drained, restart and advanced native evidence in order.")
    if len({tuple(record[k] for k in ("scope", "subscriber")) for record in records}) != 1:
        raise ValueError("Choose one source publisher/subscriber generation.")
    before, resumed, after = records
    if before["selector"] != after["selector"]:
        raise ValueError("The native publisher position selector changed.")
    if not before["position"] == resumed["position"] or resumed["position"] == after["position"]:
        raise ValueError("Native restart failed to preserve and then advance the acknowledged position.")
    if any(not re.fullmatch("[0-9a-f]{64}", record["sha256"]) for record in records):
        raise ValueError("Missing original vendor evidence hash.")
    return {"subscriber": before["subscriber"], "drained": before["position"], "restarted": resumed["position"], "advanced": after["position"]}


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    actions = p.add_subparsers(dest="action", required=True)
    for action in ("display", "restart"):
        sub = actions.add_parser(action)
        sub.add_argument("scope", help="Stable pilot generation, host and publisher binding")
        sub.add_argument("subscriber")
        sub.add_argument("evidence", type=Path, help="Fresh directory to retain raw and decoded observations")
        if action == "display":
            sub.add_argument("phase", choices=["drained", "advanced"])
            sub.add_argument("host")
            sub.add_argument("port", type=int)
            sub.add_argument("publisher")
            sub.add_argument("identity", type=Path)
            sub.add_argument("subscriber_pointer")
            sub.add_argument("position_pointer")
        else:
            sub.add_argument("log", type=Path, help="Isolated UTF-8 native startup log")
            sub.add_argument("pattern", help="Reviewed native restart-record regex")
    c = actions.add_parser("compare")
    c.add_argument("evidence", nargs=3, type=Path)
    args = p.parse_args()
    if args.action == "compare":
        print(json.dumps(compare([read_observation(directory) for directory in args.evidence]), sort_keys=True))
    else:
        if args.action == "display":
            raw, position = display(args)
            selector = [args.host, args.port, args.publisher, args.subscriber_pointer, args.position_pointer]
        else:
            raw = args.log.read_bytes()
            subscriber, position = restart(raw, args.pattern)
            if subscriber != args.subscriber:
                raise ValueError("Unexpected subscriber in native restart log.")
            selector = args.pattern
        observation = {"phase": getattr(args, "phase", "restart"), "scope": args.scope, "subscriber": args.subscriber,
                       "selector": selector, "position": position, "sha256": sha256(raw).hexdigest(),
                       "collectedUtc": datetime.now(timezone.utc).isoformat()}
        args.evidence.mkdir()
        (args.evidence / "native.bin").write_bytes(raw)
        (args.evidence / "observed.json").write_text(json.dumps(observation, indent=2), encoding="utf-8")
