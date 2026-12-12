"""Project approved source trace events into a pseudonymized replay contract."""
import argparse
from hashlib import sha256
import hmac
import json
import os
from pathlib import Path
import re

MAX_BALANCE = 9_000_000_000_000_000
RESPONSES = {"TRANSFER COMPLETE", "INSUFFICIENT FUNDS", "TRANSFER BACKED OUT"}


def money(value, positive=False):
    if type(value) is not int or not (int(positive) <= value <= MAX_BALANCE):
        raise ValueError("Expected a nonnegative integer minor-unit amount within the pilot range.")
    return value


def sanitize(raw, secret):
    if len(secret) < 32:
        raise ValueError("Supply at least 32 bytes of random HMAC key.")
    def token(field, value):
        if not isinstance(value, str) or not value.strip() or len(value) > 256:
            raise ValueError("Invalid source identity.")
        return hmac.new(secret, (field + "\0" + value).encode(), sha256).hexdigest()
    def account_map(data):
        return {token("account", key): money(value) for key, value in sorted(data.items())}
    initial = account_map(raw["openingBalances"])
    if len(initial) < 2:
        raise ValueError("Select at least two approved accounts.")
    units = []
    requests = {}
    for event in raw["units"]:
        src, dst = (token("account", event[k]) for k in ("debitAccount", "creditAccount"))
        request = token("request", event["requestId"])
        cents = money(event["minorUnits"], positive=True)
        mode = event["action"]
        response = event["terminal"]
        balances = account_map(event["balancesAfter"])
        if (src == dst or src not in initial or dst not in initial or set(balances) != {src, dst}
                or mode not in {"SYNCPOINT", "BACKOUT"} or response not in RESPONSES):
            raise ValueError("A unit has an invalid participant, observed response or syncpoint decision.")
        unit = dict(request=request, debit=src, credit=dst, amount=cents, action=mode, terminal=response, balancesAfter=balances)
        if request in requests and unit != requests[request]:
            raise ValueError("Conflicting reuse of a source request ID.")
        requests[request] = unit
        units.append(unit)
    if not units:
        raise ValueError("The source trace has no completed units.")
    return {"version": 1, "openingBalances": initial, "units": units}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("sanitized", type=Path)
    args = parser.parse_args()
    trace = sanitize(json.loads(args.source.read_text()), bytes.fromhex(os.environ["TRACE_HMAC_KEY_HEX"]))
    with args.sanitized.open("x", encoding="utf-8") as outfile:
        json.dump(trace, outfile, indent=2)
