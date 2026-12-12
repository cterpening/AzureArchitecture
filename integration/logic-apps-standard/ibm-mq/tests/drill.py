"""Drive the deployable workflow against IBM MQ Developer and an independently signed Azurite inbox."""
from contextlib import ExitStack
from datetime import datetime, timedelta, timezone
import json
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
import time
from uuid import uuid4
from collections import Counter
import socket

from azure.core.exceptions import ServiceRequestError, ServiceResponseError
from azure.storage.blob import BlobServiceClient, ContainerSasPermissions, generate_container_sas
from azure.storage.queue import QueueClient, QueueSasPermissions, generate_queue_sas
import base64
import requests
import urllib3

from workflow import execute, WorkflowError

ROOT = Path(__file__).resolve().parents[1]
MQ = os.environ.get("IBM_MQ_DEV_IMAGE", "icr.io/ibm-messaging/mq:9.4.0.30-r1")
AZURITE = os.environ.get("AZURITE_IMAGE", "mcr.microsoft.com/azure-storage/azurite:3.35.0")


def drill():
    run_id = uuid4().hex[:8]
    account = "pilotmq"
    key = base64.b64encode(secrets.token_bytes(64)).decode()
    env = dict(os.environ, AZURITE_ACCOUNTS=account + ":" + key)
    def docker(*args):
        result = subprocess.run(["docker", *args], env=env, capture_output=True, encoding="utf-8", errors="replace", timeout=180)
        if result.returncode:
            raise RuntimeError(result.stderr)
        return result.stdout.strip()
    def switch(name, running):
        args = ["start", name] if running else ["stop", "--time", "30", name]
        proc = subprocess.Popen(["docker", *args], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        deadline = time.monotonic() + 240
        while time.monotonic() < deadline:
            state = docker("inspect", "--format", "{{.State.Running}}", name)
            if state == str(running).lower():
                return
            if proc.poll() is not None and proc.returncode:
                raise RuntimeError("Docker failed to switch " + name)
            time.sleep(.5)
        proc.terminate()
        raise TimeoutError("Container did not reach requested state: " + name)

    definition = json.loads((ROOT / "workflow/mq-inbox/workflow.json").read_text())["definition"]
    assert definition["triggers"]["Poll"]["runtimeConfiguration"]["concurrency"]["runs"] == 1
    with ExitStack() as stack:
        temp = Path(stack.enter_context(tempfile.TemporaryDirectory()))
        secret = "Aa1!" + secrets.token_urlsafe(20)
        (temp / "mqAppPassword").write_text(secret)
        (temp / "mqAdminPassword").write_text(secrets.token_urlsafe(20) + "!Aa1")
        mq, blob = "mq-inbox-" + run_id, "mq-store-" + run_id
        for name in (mq, blob):
            stack.callback(lambda n=name: subprocess.run(["docker", "rm", "-f", "-v", n], capture_output=True))
        with ExitStack() as sockets:
            ports = []
            for _ in range(3):
                reserve = sockets.enter_context(socket.socket())
                reserve.bind(("127.0.0.1", 0))
                ports.append(reserve.getsockname()[1])
        mq_port, blob_port, queue_port = ports
        docker("create", "--name", mq, "--mount", f"type=bind,source={temp},target=/run/secrets,readonly",
               "-p", f"127.0.0.1:{mq_port}:9443", "-e", "LICENSE=accept", "-e", "MQ_QMGR_NAME=QM1", MQ)
        docker("create", "--name", blob, "-e", "AZURITE_ACCOUNTS", "-p", f"127.0.0.1:{blob_port}:10000", "-p", f"127.0.0.1:{queue_port}:10001", AZURITE,
               "azurite", "--blobHost", "0.0.0.0", "--queueHost", "0.0.0.0", "--silent")
        switch(blob, True)
        switch(mq, True)
        origin = f"https://127.0.0.1:{mq_port}"
        mqurl = origin + "/ibmmq/rest/v2/messaging/qmgr/QM1/queue/DEV.QUEUE.1/message"
        store = f"http://127.0.0.1:{blob_port}/{account}"
        client = BlobServiceClient(store, credential=key, api_version="2023-11-03", retry_total=0)
        archive = "ibm-mq-receipts"
        deadline = time.monotonic() + 45
        while True:
            try:
                client.create_container(archive)
                break
            except (ServiceRequestError, ServiceResponseError):
                if time.monotonic() >= deadline:
                    raise
                time.sleep(.5)
        sas = generate_container_sas(account, archive, account_key=key,
                                     permission=ContainerSasPermissions(read=True, create=True, write=True),
                                     expiry=datetime.now(timezone.utc) + timedelta(minutes=45))
        inbox = client.get_container_client(archive)
        queue_base = f"http://127.0.0.1:{queue_port}/{account}"
        queue_name = "ibm-mq-ready"
        notifications = QueueClient(queue_base, queue_name, credential=key, api_version="2023-11-03")
        notifications.create_queue()
        queue_sas = generate_queue_sas(account, queue_name, account_key=key, permission=QueueSasPermissions(add=True),
                                       expiry=datetime.now(timezone.utc) + timedelta(minutes=45))
        mq_session = requests.Session()
        mq_session.auth = ("app", secret)
        mq_session.verify = False  # Per-run vendor development certificate on a loopback-only Docker port.
        urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)
        params = dict(mqOrigin=origin, queueManager="QM1", queueName="DEV.QUEUE.1", mqUser="app", mqPassword=secret,
                      inboxUrl=store + "/" + archive, queueUrl=queue_base + "/" + queue_name)
        def ready():
            end = time.monotonic() + 180
            while time.monotonic() < end:
                try:
                    if mq_session.get(mqurl, timeout=3).status_code in (200, 204):
                        return
                except requests.RequestException:
                    pass
                time.sleep(1)
            state = docker("inspect", "--format", "{{.State.Status}} exit={{.State.ExitCode}}", mq)
            raise TimeoutError("IBM MQ messaging service did not become ready: " + state + "\n" + docker("logs", "--tail", "18", mq))

        def transport(name, inputs):
            uri = inputs["uri"]
            auth = inputs["authentication"]
            headers = inputs.get("headers", {})
            method = inputs["method"]
            if auth["type"] == "Basic":
                assert uri == mqurl and auth["username"] == "app" and auth["password"] == secret
                r = mq_session.request(method, uri, params=inputs.get("queries"), headers=headers, timeout=10)
            else:
                assert auth == {"type": "ManagedServiceIdentity", "audience": "https://storage.azure.com/"}
                if name == "Notify":
                    assert uri == params["queueUrl"] + "/messages"
                    r = requests.post(uri + "?" + queue_sas, headers=headers, data=inputs["body"], timeout=10)
                else:
                    assert uri.startswith(store + "/" + archive + "/QM1/DEV.QUEUE.1/")
                    r = requests.request(method, uri + "?" + sas, headers=headers, json=inputs.get("body"), timeout=10)
            body = r.json() if r.content and "application/json" in r.headers.get("Content-Type", "") else r.text
            return {"statusCode": r.status_code, "headers": r.headers, "body": body}

        def send(payload, correlation):
            r = mq_session.post(mqurl, data=payload.encode(), headers={"Content-Type": "text/plain;charset=utf-8",
                "ibm-mq-rest-csrf-token": "pilot", "ibm-mq-md-correlationId": correlation, "ibm-mq-md-persistence": "persistent"}, timeout=10)
            assert r.status_code == 201, r.status_code
            return r.headers["ibm-mq-md-messageId"]
        ready()
        assert execute(definition, params, transport)["Idle"] == "Succeeded"
        corr = secrets.token_hex(24)
        first = send('{"transfer":"A1","units":17}', corr)
        second = send("second physical message", corr)
        def disconnect(name, inputs):
            if name == "Acknowledge":
                raise ConnectionError("Injected disconnect after durable Blob commit.")
            return transport(name, inputs)
        try:
            execute(definition, params, disconnect)
        except ConnectionError:
            pass
        else:
            raise AssertionError("Injected failure was missed")
        path = "QM1/DEV.QUEUE.1/" + first + ".json"
        persisted = json.loads(inbox.get_blob_client(path).download_blob().readall())
        assert persisted["correlationId"] == corr and persisted["messageId"] == first and json.loads(persisted["text"])["units"] == 17
        switch(mq, False)
        switch(mq, True)
        ready()
        assert mq_session.get(mqurl, timeout=10).headers["ibm-mq-md-messageId"] == first
        repeated = execute(definition, params, transport)
        assert repeated["Store"] == "Failed" and repeated["Acknowledge"] == "Succeeded"
        assert execute(definition, params, transport)["Acknowledge"] == "Succeeded"
        assert execute(definition, params, transport)["Idle"] == "Succeeded"
        assert len(list(inbox.list_blobs())) == 2
        second_receipt = json.loads(inbox.get_blob_client("QM1/DEV.QUEUE.1/" + second + ".json").download_blob().readall())
        assert second_receipt["correlationId"] == corr and second_receipt["text"] == "second physical message"
        pointers = Counter(x.content for x in notifications.receive_messages(messages_per_page=3, max_messages=3))
        assert pointers == {path: 2, "QM1/DEV.QUEUE.1/" + second + ".json": 1}, pointers
        for pointer in pointers:
            assert json.loads(inbox.get_blob_client(pointer).download_blob().readall())["correlationId"] == corr
        collision = send("payload must not be acknowledged", corr)
        inbox.upload_blob("QM1/DEV.QUEUE.1/" + collision + ".json", b'{"different":true}')
        try:
            execute(definition, params, transport)
        except WorkflowError as exc:
            assert str(exc) == "ReceiptCollision"
        else:
            raise AssertionError("Conflicting receipt was accepted")
        assert mq_session.get(mqurl, timeout=10).headers["ibm-mq-md-messageId"] == collision
    print("Verified real IBM MQ persistent messages, correlation and message IDs, queue-manager restart, durable receipts, duplicate and collision handling.")


if __name__ == "__main__":
    drill()
