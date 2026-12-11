"""Render the federated AKS pricing Job for one immutable input snapshot."""
import argparse
import json
from pathlib import Path
import re
from uuid import UUID


def manifest(contract, image, claim, batch):
    if not re.fullmatch(r"[a-z0-9./:_-]+@sha256:[0-9a-f]{64}", image):
        raise ValueError("Provide a registry image pinned by digest")
    for value in (batch, claim):
        if not re.fullmatch(r"[a-z0-9](?:[-a-z0-9]{0,38}[a-z0-9])?", value):
            raise ValueError("Batch and claim must be DNS labels up to 40 characters")
    host = contract["sqlHost"]
    if len(host) > 253 or not re.fullmatch(r"(?:[a-z0-9](?:[-a-z0-9]*[a-z0-9])?\.)+[a-z]{2,}", host):
        raise ValueError("Provide the SQL server DNS hostname")
    database = contract["database"]
    if not isinstance(database, str) or not database or len(database) > 128:
        raise ValueError("Provide the SQL database name")
    client = str(UUID(contract["clientId"]))
    ns = "refactor"
    sa = "pricing"
    job = {"apiVersion": "batch/v1", "kind": "Job", "metadata": {"name": "pricing-" + batch, "namespace": ns},
           "spec": {"backoffLimit": 2, "template": {"metadata": {"labels": {"azure.workload.identity/use": "true"}},
               "spec": {"serviceAccountName": sa, "restartPolicy": "Never",
                   "securityContext": {"seccompProfile": {"type": "RuntimeDefault"}},
                   "containers": [{"name": sa, "image": image, "env": [
                       {"name": "SQL_HOST", "value": host}, {"name": "SQL_DATABASE", "value": database}],
                       "securityContext": {"allowPrivilegeEscalation": False, "readOnlyRootFilesystem": True,
                                           "runAsNonRoot": True, "capabilities": {"drop": ["ALL"]}},
                       "volumeMounts": [{"name": "input", "mountPath": "/input", "readOnly": True},
                                        {"name": "temp", "mountPath": "/tmp"}]}],
                   "volumes": [{"name": "input", "persistentVolumeClaim": {"claimName": claim, "readOnly": True}},
                               {"name": "temp", "emptyDir": {}}]}}}}
    return {"apiVersion": "v1", "kind": "List", "items": [
        {"apiVersion": "v1", "kind": "Namespace", "metadata": {"name": ns}},
        {"apiVersion": "v1", "kind": "ServiceAccount", "metadata": {"name": sa, "namespace": ns,
              "annotations": {"azure.workload.identity/client-id": client}}}, job]}


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for arg in ("contract", "image", "claim", "batch"):
        cli.add_argument(arg)
    args = cli.parse_args()
    print(json.dumps(manifest(json.loads(Path(args.contract).read_text(encoding="utf-8-sig")), args.image, args.claim, args.batch), indent=2))
