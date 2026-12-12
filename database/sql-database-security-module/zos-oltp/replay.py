"""Replay sanitized terminal events and reconcile all published responses and balances."""
import argparse
import json
import os
from pathlib import Path

import requests

from service import request_fields


def replay(trace, post, balances):
    if trace.get("version") != 1 or balances() != trace["openingBalances"]:
        raise ValueError("Target opening balances differ from the source trace.")
    observed = dict(trace["openingBalances"])
    seen = set()
    for idx, event in enumerate(trace["units"], 1):
        request = {k: event[k] for k in ("request", "debit", "credit", "amount", "action")}
        request_fields(request)
        output = post(request)
        expected = {"terminal": event["terminal"], "debitAfter": event["balancesAfter"][event["debit"]],
                    "creditAfter": event["balancesAfter"][event["credit"]]}
        if output != expected:
            raise ValueError(f"Terminal response or returned account balance differs in unit {idx}.")
        if event["request"] not in seen:
            observed.update(event["balancesAfter"])
            seen.add(event["request"])
        if balances() != observed:
            raise ValueError(f"Persisted balances differ after unit {idx}.")
    return {"units": len(trace["units"]), "uniqueRequests": len(seen), "accounts": len(observed), "totalMinorUnits": sum(observed.values())}


if __name__ == "__main__":
    import re
    from azure.identity import DefaultAzureCredential
    from service import azure_connection
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path)
    parser.add_argument("terminal", help="HTTPS terminal API origin")
    args = parser.parse_args()
    if not re.fullmatch(r"https://[A-Za-z0-9.-]+(?::[0-9]+)?", args.terminal):
        parser.error("Use an HTTPS terminal origin without a path.")
    credential = DefaultAzureCredential()
    client = requests.Session()
    def post(request):
        token = credential.get_token(os.environ["TERMINAL_SCOPE"]).token
        response = client.post(args.terminal + "/transfer", headers={"Authorization": "Bearer " + token},
                               allow_redirects=False, json=request, timeout=30)
        response.raise_for_status()
        return response.json()
    def balances():
        cn = azure_connection(credential, os.environ["SQL_HOST"], os.environ["SQL_DATABASE"])
        try:
            return {k.strip(): int(v) for k, v in cn.cursor().execute("SELECT AccountKey,Balance FROM dbo.ZosPilotAccount")}
        finally:
            cn.close()
    print(json.dumps(replay(json.loads(args.trace.read_text()), post, balances), indent=2))
