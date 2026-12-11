"""Prepare Azure Batch job and task request files for a specific immutable ledger transfer."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from urllib.parse import quote, urlsplit
import uuid


def build(contract, batch_id, input_name, worker):
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]{0,47}", batch_id):
        raise ValueError("Use a 1–48 character Azure Batch identifier made of letters, numbers, underscores or hyphens.")
    if not input_name or any(p in {"", ".", ".."} for p in input_name.split("/")) or "\\" in input_name:
        raise ValueError("Supply an input blob name relative to ledger-input.")
    input_url, control_url = (contract[k].rstrip("/") for k in ("input_url", "control_url"))
    source, control = urlsplit(input_url), urlsplit(control_url)
    if (source.scheme != "https" or control.scheme != "https" or source.netloc != control.netloc or
            source.path != "/ledger-input" or control.path != "/ledger-control" or source.query or control.query or
            source.fragment or control.fragment or source.username or source.password):
        raise ValueError("Use the private input and control container URLs from the same storage account.")
    uuid.UUID(contract["client_id"])
    if not re.fullmatch(r"/subscriptions/[\w-]+/resourceGroups/[^/]+/providers/Microsoft\.ManagedIdentity/userAssignedIdentities/[^/]+",
                        contract["identity_id"], re.IGNORECASE):
        raise ValueError("Use the worker managed identity's Azure resource ID.")
    digest = hashlib.sha256(worker).hexdigest()
    code_name = f"code/{digest}/reconcile.py"
    name = "ledger-" + batch_id
    job = {"id": name, "poolInfo": {"poolId": contract["pool"]}}
    env = {"LEDGER_SOURCE": input_url + "/" + quote(input_name, safe="/"), "LEDGER_CONTROL": control_url + "/" + name + ".json",
           "LEDGER_CLIENT_ID": contract["client_id"], "LEDGER_CODE_HASH": digest}
    task = {
        "id": "reconcile", "displayName": name, "constraints": {"maxTaskRetryCount": 2},
        "commandLine": ("/bin/bash -c 'printf \"%s  reconcile.py\\n\" \"$LEDGER_CODE_HASH\" | sha256sum -c - && "
                        "exec python3 reconcile.py --source \"$LEDGER_SOURCE\" --control \"$LEDGER_CONTROL\" "
                        "--identity-client-id \"$LEDGER_CLIENT_ID\"'"),
        "resourceFiles": [{"httpUrl": input_url + "/" + code_name, "filePath": "reconcile.py",
                           "identityReference": {"resourceId": contract["identity_id"]}}],
        "environmentSettings": [{"name": k, "value": value} for k, value in env.items()],
    }
    return job, task, code_name


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--contract", required=True, type=Path)
    parser.add_argument("--batch-id", required=True)
    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    contract = json.loads(args.contract.read_text(encoding="utf-8-sig"))
    job, task, code = build(contract, args.batch_id, args.input, Path(__file__).with_name("reconcile.py").read_bytes())
    args.output.mkdir()
    for filename, data in (("job.json", job), ("task.json", task)):
        (args.output / filename).write_text(json.dumps(data, indent=2), encoding="utf-8")
    print(code)
