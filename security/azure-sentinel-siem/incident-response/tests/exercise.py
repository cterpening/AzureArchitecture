"""Send approved and denied incidents through the published runbook and a running pilot application."""

import base64
from contextlib import ExitStack
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys
from threading import Thread
import time
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4

from azure.storage.blob import (
    BlobServiceClient,
    ContainerSasPermissions,
    ContentSettings,
    generate_container_sas,
)

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from pilot_access import access_allowed

IMAGE = "mcr.microsoft.com/azure-storage/azurite@sha256:647c63a91102a9d8e8000aab803436e1fc85fbb285e7ce830a82ee5d6661cf37"
WORKSPACE = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/soc/providers/Microsoft.OperationalInsights/workspaces/pilot"


def docker(*args):
    return subprocess.check_output(["docker", *args], text=True, timeout=120).strip()


def exercise():
    with ExitStack() as stack:
        key = base64.b64encode(secrets.token_bytes(48)).decode()
        acct = "socpilot"
        name = "sentinel-drill-" + uuid4().hex[:10]
        docker(
            "run",
            "-d",
            "--name",
            name,
            "-p",
            "127.0.0.1::10000",
            "-e",
            f"AZURITE_ACCOUNTS={acct}:{key}",
            IMAGE,
            "azurite-blob",
            "--blobHost",
            "0.0.0.0",
            "--silent",
        )
        stack.callback(docker, "rm", "-fv", name)
        base = (
            "http://127.0.0.1:"
            + docker("port", name, "10000/tcp").split(":")[-1]
            + "/"
            + acct
        )
        service = BlobServiceClient(
            base, credential=key, api_version="2023-11-03", retry_total=0
        )
        for attempt in range(35):
            try:
                service.get_service_properties()
                break
            except Exception:
                if attempt == 34:
                    raise
                time.sleep(1)
        containers = {
            n: service.create_container(n) for n in ("approvals", "blocks", "receipts")
        }

        def sas(container, write):
            perm = ContainerSasPermissions(read=True, create=write, write=write)
            query = generate_container_sas(
                acct,
                container,
                account_key=key,
                permission=perm,
                expiry=datetime.now(timezone.utc) + timedelta(minutes=30),
            )
            return containers[container].url + "?" + query

        tokens = {n: sas(n, n != "approvals") for n in containers}
        subject, coworker = str(uuid4()), str(uuid4())
        callers = {secrets.token_hex(16): subject, secrets.token_hex(16): coworker}

        class Workload(BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass

            def do_GET(self):
                oid = callers.get(
                    self.headers.get("Authorization", "").removeprefix("Bearer ")
                )
                code = (
                    401
                    if oid is None
                    else (200 if access_allowed(containers["blocks"], oid) else 403)
                )
                self.send_response(code)
                self.end_headers()

        pilot = ThreadingHTTPServer(("127.0.0.1", 0), Workload)
        Thread(target=pilot.serve_forever, daemon=True).start()
        stack.callback(pilot.server_close)
        stack.callback(pilot.shutdown)

        def status(oid):
            bearer = next(k for k, v in callers.items() if v == oid)
            try:
                with urlopen(
                    Request(
                        f"http://127.0.0.1:{pilot.server_port}/",
                        headers={"Authorization": "Bearer " + bearer},
                    )
                ) as response:
                    return response.status
            except HTTPError as error:
                return error.code

        def run(incident, *, grants=None, lose_ack=False, ok=True, group=WORKSPACE):
            result = subprocess.run(
                [
                    "pwsh",
                    "-NoProfile",
                    "-File",
                    str(Path(__file__).with_name("fixture-store.ps1")),
                    incident,
                    group,
                    subject,
                ],
                env=dict(
                    os.environ,
                    PILOT_TEST_CONTAINERS=json.dumps(grants or tokens),
                    PILOT_TEST_DROP_ACK="1" if lose_ack else "0",
                ),
                capture_output=True,
                text=True,
                timeout=40,
            )
            if not ok:
                assert result.returncode != 0, result.stdout
                return result.stderr
            assert result.returncode == 0, result.stderr
            return json.loads(result.stdout)["outcome"]

        def approval(incident, decision, oid=subject):
            doc = {
                "incidentId": incident,
                "subjectId": oid,
                "decision": decision,
                "expiresAt": (
                    datetime.now(timezone.utc) + timedelta(hours=1)
                ).isoformat(),
            }
            blob = containers["approvals"].get_blob_client(
                incident.split("/")[-1] + ".json"
            )
            blob.upload_blob(
                json.dumps(doc),
                overwrite=True,
                content_settings=ContentSettings(content_type="application/json"),
            )

        def incident():
            return (
                WORKSPACE
                + "/providers/Microsoft.SecurityInsights/incidents/"
                + str(uuid4())
            )

        first = incident()
        assert status(subject) == 200 and run(first) == "AwaitingApproval"
        approval(first, "Approve", coworker)
        assert run(first) == "InvalidApproval" and status(coworker) == 200
        approval(first, "Deny")
        assert run(first) == "Denied"
        approval(first, "Approve")
        assert run(first) == "Denied" and status(subject) == 200
        second = incident()
        approval(second, "Approve")
        assert (
            run(second, grants=dict(tokens, blocks=sas("blocks", False)))
            == "ActionDenied"
            and status(subject) == 200
        )
        assert "lost the successful block acknowledgement" in run(
            second, lose_ack=True, ok=False
        )
        assert status(subject) == 403 and status(coworker) == 200
        assert run(second) == "Applied" and run(second) == "Applied"
        blocks = list(containers["blocks"].list_blob_names())
        assert blocks == [subject + "/" + second.split("/")[-1] + ".json"]
        audit = set(containers["receipts"].list_blob_names())
        assert {
            second.split("/")[-1] + "/" + v + ".json"
            for v in ("decision", "ActionDenied", "Applied")
        } <= audit
        containers["blocks"].delete_blob(blocks[0])
        assert run(second) == "Applied" and status(subject) == 200
        assert "outside the assigned workspace" in run(
            second.replace("/workspaces/pilot/", "/workspaces/foreign/"), ok=False
        )
        print(
            "Approved pilot access changed 200 to 403 and returned to 200 on release. A read-only credential recorded ActionDenied. Replays, a denied case, a lost acknowledgement and a second user were verified."
        )


if __name__ == "__main__":
    exercise()
