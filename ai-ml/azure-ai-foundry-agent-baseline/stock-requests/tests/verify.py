"""Run the actual agents, request service and stockroom against a fresh Cosmos DB emulator."""

import base64
from contextlib import ExitStack
import json
from pathlib import Path
import secrets
import subprocess
import sys
import tempfile
import time
from uuid import uuid4

from agent_framework.openai import OpenAIChatClient
from azure.cosmos import CosmosClient, PartitionKey
from fastapi import Header
from fastapi.testclient import TestClient
import httpx
from openai import AsyncOpenAI

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from service import stockroom_app, workflow_app
from specialists import Specialists

IMAGE = "mcr.microsoft.com/cosmosdb/linux/azure-cosmos-emulator@sha256:84c17aaea89478e4bad9a6136ef3980952c4e19d482d82306c8d756127082c37"


def docker(*args):
    return subprocess.check_output(
        ["docker", *args], encoding="utf-8", timeout=150
    ).strip()


def emulator(stack):
    folder = Path(stack.enter_context(tempfile.TemporaryDirectory()))
    key = base64.b64encode(secrets.token_bytes(32)).decode()
    secret = folder / "key"
    secret.write_text(key, encoding="ascii")
    name = "stock-cosmos-" + uuid4().hex[:10]
    docker(
        "run",
        "-d",
        "--name",
        name,
        "-p",
        "127.0.0.1::8081",
        "--mount",
        f"type=bind,src={secret},dst=/fixture/key,readonly",
        IMAGE,
        "--protocol",
        "http",
        "--key-file",
        "/fixture/key",
    )
    stack.callback(docker, "rm", "-fv", name)
    port = docker("port", name, "8081/tcp").split(":")[-1]
    endpoint = "http://127.0.0.1:" + port
    deadline = time.monotonic() + 90
    while True:
        try:
            cosmos = CosmosClient(
                endpoint,
                key,
                enable_endpoint_discovery=False,
                retry_total=0,
                connection_timeout=3,
            )
            db = cosmos.create_database("pilot")
            break
        except Exception:
            if time.monotonic() >= deadline:
                raise
            time.sleep(1)
    return [
        db.create_container(id=kind, partition_key=PartitionKey(path="/requestId"))
        for kind in ("requests", "orders")
    ]


def main():
    with ExitStack() as stack:
        requests, orders = emulator(stack)

        # Switch fixture identities only at construction of the local apps.
        def identity(x_fixture_identity: str = Header(...)):
            return {
                "oid": x_fixture_identity,
                "scp": (
                    "Orders.Access"
                    if x_fixture_identity in {"employee", "manager", "dual"}
                    else ""
                ),
                "roles": {
                    "employee": ["Orders.Submit"],
                    "manager": ["Orders.Approve"],
                    "dual": ["Orders.Submit", "Orders.Approve"],
                    "workflow": ["Orders.Issue"],
                    "app-only": ["Orders.Submit"],
                }.get(x_fixture_identity, []),
            }

        stock = TestClient(stockroom_app(orders, "workflow", identity))
        calls = []
        fail_once = {"review": True, "ack": True}

        def model_reply(req):
            payload = json.loads(req.content)
            assert req.url.path.endswith("/responses")
            schema = payload["text"]["format"]["name"]
            calls.append(schema)
            pieces = payload["input"][-1]["content"]
            message = (
                pieces
                if isinstance(pieces, str)
                else "".join(p["text"] for p in pieces if p["type"] == "input_text")
            )
            if schema == "Plan":
                assert "paper" in message.lower()
                content = {"sku": "A4-PAPER", "quantity": 3}
            else:
                handoff = json.loads(message)
                assert (
                    handoff["plan"] == {"sku": "A4-PAPER", "quantity": 3}
                    and handoff["totalCents"] == 1920
                )
                if fail_once.pop("review", False):
                    return httpx.Response(
                        503, json={"error": {"message": "Reviewer temporarily offline"}}
                    )
                content = {
                    "verdict": "within_policy",
                    "reason": "The request and catalog agree.",
                }
            return httpx.Response(
                200,
                json={
                    "id": "resp_pilot",
                    "object": "response",
                    "created_at": 1,
                    "status": "completed",
                    "model": "pilot",
                    "parallel_tool_calls": False,
                    "tool_choice": "auto",
                    "tools": [],
                    "output": [
                        {
                            "type": "message",
                            "id": "msg_pilot",
                            "status": "completed",
                            "role": "assistant",
                            "content": [
                                {
                                    "type": "output_text",
                                    "text": json.dumps(content),
                                    "annotations": [],
                                }
                            ],
                        }
                    ],
                },
            )

        def send_order(order):
            res = stock.post(
                "/orders", headers={"x-fixture-identity": "workflow"}, json=order
            )
            res.raise_for_status()
            if fail_once.pop("ack", False):
                raise httpx.ReadTimeout("Lost acknowledgement")
            return res.json()

        def restarted():
            model = AsyncOpenAI(
                api_key="fixture",
                base_url="http://model.local/v1",
                max_retries=0,
                http_client=httpx.AsyncClient(
                    transport=httpx.MockTransport(model_reply)
                ),
            )
            agents = Specialists(OpenAIChatClient(model="pilot", async_client=model))
            return TestClient(
                workflow_app(requests, agents, send_order, identity),
                raise_server_exceptions=False,
            )

        client = restarted()

        def post(path, who="employee", body=None):
            return client.post(path, headers={"x-fixture-identity": who}, json=body)

        key = str(uuid4())
        path = "/requests/" + key
        assert (
            post(path, who="app-only", body={"message": "Send paper"}).status_code
            == 403
        )
        assert (
            post(path, body={"message": "Send three boxes of A4 paper"}).status_code
            == 200
        )
        assert (
            post(path, body={"message": "Change the original request"}).status_code
            == 409
        )
        assert post(path + "/review").status_code == 503
        assert requests.read_item(key, partition_key=key)["stage"] == "planned"
        client = restarted()
        assert post(path + "/review").json()["stage"] == "awaiting_approval"
        assert calls == ["Plan", "Review", "Review"], calls
        assert post(path + "/decision", body={"decision": "approve"}).status_code == 403
        assert post(path + "/dispatch", who="manager").status_code == 409
        assert (
            post(
                path + "/decision", who="manager", body={"decision": "approve"}
            ).json()["stage"]
            == "approved"
        )
        assert post(path + "/dispatch", who="manager").status_code == 503
        client = restarted()
        done = post(path + "/dispatch", who="manager").json()
        assert done["stage"] == "issued" and done["receipt"]["totalCents"] == 1920, done
        assert (
            post(path + "/dispatch", who="manager").json()["receipt"] == done["receipt"]
        )
        assert (
            stock.post(
                "/orders",
                headers={"x-fixture-identity": "employee"},
                json=done["receipt"],
            ).status_code
            == 403
        )
        assert (
            stock.post(
                "/orders",
                headers={"x-fixture-identity": "workflow"},
                json=dict(done["receipt"], quantity=2),
            ).status_code
            == 409
        )
        second = str(uuid4())
        rejected = "/requests/" + second
        assert (
            post(
                rejected, "dual", {"message": "Order three boxes of A4 paper"}
            ).status_code
            == 200
        )
        assert post(rejected + "/review", "dual").json()["stage"] == "awaiting_approval"
        assert (
            post(rejected + "/decision", "dual", {"decision": "approve"}).status_code
            == 403
        )
        assert (
            post(rejected + "/decision", "manager", {"decision": "deny"}).json()[
                "stage"
            ]
            == "denied"
        )
        assert (
            post(rejected + "/decision", "manager", {"decision": "approve"}).status_code
            == 409
        )
        assert post(rejected + "/dispatch", "manager").status_code == 409
        saved = list(orders.read_all_items())
        assert len(saved) == 1 and saved[0]["id"] == key
        print(
            "The catalog handoff survived a reviewer outage. Approval and a lost stockroom acknowledgement produced one 1,920-cent order. Self-approval, replay conflicts and dispatch after denial were rejected."
        )


if __name__ == "__main__":
    main()
