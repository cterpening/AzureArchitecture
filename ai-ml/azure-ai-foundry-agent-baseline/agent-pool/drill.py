"""Run the agent factory against local HTTP model fixtures and a disposable Redis vector index."""

import json
import math
import struct
import subprocess
import time
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import Thread
from types import SimpleNamespace
from urllib.error import HTTPError
from urllib.parse import urlsplit
from uuid import uuid4

import redis
from azure.cosmos.exceptions import (
    CosmosResourceExistsError,
    CosmosResourceNotFoundError,
    CosmosAccessConditionFailedError,
)
from fastapi.testclient import TestClient

from app import create_api
from cloud import Foundry, Search, Conversation, edition, request
from publish import publish
from router import Router, registry

IMAGE = "redis@sha256:2bde1a2433be5f310d1be735ac9024348caee9e03de84e20f17bc324d8c04177"
CATALOG = Path(__file__).with_name("agents.json")
EXAMPLES = json.loads(CATALOG.read_text())
CLAIMS = {"oid": str(uuid4()), "roles": ["Pool.inventory", "Pool.shipping"]}
DIM = 4


@contextmanager
def vector_store():
    name = "agent-pool-" + uuid4().hex[:12]
    subprocess.run(
        ["docker", "run", "--name", name, "-d", "-p", "127.0.0.1::6379", IMAGE],
        check=True,
        capture_output=True,
    )
    try:
        address = subprocess.check_output(
            ["docker", "port", name, "6379/tcp"], text=True
        ).strip()
        client = redis.Redis(
            host="127.0.0.1",
            port=int(address.split(":")[-1]),
            protocol=2,
            socket_timeout=5,
        )
        for _ in range(60):
            try:
                if client.ping():
                    break
            except redis.ConnectionError:
                pass
            time.sleep(0.5)
        client.execute_command(
            "FT.CREATE",
            "utterances",
            "ON",
            "HASH",
            "PREFIX",
            1,
            "doc:",
            "SCHEMA",
            "agent",
            "TAG",
            "capability",
            "TAG",
            "edition",
            "TAG",
            "embedding",
            "VECTOR",
            "HNSW",
            6,
            "TYPE",
            "FLOAT32",
            "DIM",
            DIM,
            "DISTANCE_METRIC",
            "COSINE",
        )
        yield client
    finally:
        subprocess.run(["docker", "rm", "-f", name], check=True, capture_output=True)


class FixtureCredential:
    def get_token(self, scope):
        assert scope in {
            "https://search.azure.com/.default",
            "https://cognitiveservices.azure.com/.default",
        }
        return SimpleNamespace(token="local-drill")


class ModelFixture(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        assert self.headers["Authorization"] == "Bearer local-drill"
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        deployment = body["model"]
        self.server.calls.append(deployment)
        if deployment in self.server.down:
            self.send_error(503)
            return
        if self.path == "/openai/v1/embeddings":
            assert body["dimensions"] == DIM and deployment == "embedding"
            result = {
                "data": [
                    {
                        "embedding": self.server.vectors.get(
                            body["input"], [0.0, 0.0, 0.0, 1.0]
                        )
                    }
                ]
            }
        else:
            assert self.path == "/openai/v1/chat/completions"
            if deployment == "selector":
                schema = body["response_format"]["json_schema"]["schema"]
                self.server.choices = schema["properties"]["id"]["enum"]
                message = json.dumps({"id": self.server.choice})
            else:
                assert body["messages"][0]["role"] == "system"
                message = "Reviewed by " + deployment
            result = {"choices": [{"message": {"content": message}}]}
        data = json.dumps(result).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


@contextmanager
def model_fixture():
    with ThreadingHTTPServer(("127.0.0.1", 0), ModelFixture) as server:
        server.calls = []
        server.choices = []
        server.down = set()
        server.choice = "inventory-backup"
        primary = [1.0, 0.0, 0.0, 0.0]
        backup = [0.75, math.sqrt(1 - 0.75**2), 0.0, 0.0]
        shipping = [0.0, 0.0, 1.0, 0.0]
        freight = [0.0, 0.0, 0.6, 0.8]
        server.vectors = {
            u: v
            for agent, v in zip(EXAMPLES, [primary, backup, shipping, freight])
            for u in agent["examples"]
        }
        server.vectors.update(
            direct=primary, ambiguous=[0.935, 0.355, 0.0, 0.0], shipping=shipping
        )
        worker = Thread(target=server.serve_forever, daemon=True)
        worker.start()

        def transport(url, token, body):
            parsed = urlsplit(url)
            assert (
                parsed.netloc == "local-model.openai.azure.com"
                and parsed.scheme == "https"
            )
            return request(
                f"http://127.0.0.1:{server.server_port}" + parsed.path, token, body
            )

        try:
            yield server, Foundry(
                FixtureCredential(),
                "local-model",
                "embedding",
                "selector",
                DIM,
                transport,
            )
        finally:
            server.shutdown()
            worker.join()


class RedisSearchTransport:
    """Translate the two Azure document operations to a real HNSW index for this drill."""

    def __init__(self, client, revision):
        self.client = client
        self.revision = revision
        self.schema = None
        self.fail_upload = False

    def __call__(self, url, token, body, method, headers):
        parsed = urlsplit(url)
        assert (
            token == "local-drill"
            and parsed.netloc == "local-search.search.windows.net"
        )
        assert parsed.query == "api-version=2024-07-01"
        if parsed.path == "/indexes/agents":
            if method == "PUT":
                assert headers == {"If-None-Match": "*"}
                self.schema = body
            elif self.schema is None:
                raise HTTPError(url, 404, "missing", {}, None)
            return self.schema
        if parsed.path.endswith("/docs/index"):
            rows = []
            for i, doc in enumerate(body["value"]):
                assert doc["@search.action"] == "upload"
                ok = not self.fail_upload or i != 0
                if ok:
                    self.client.hset(
                        "doc:" + doc["id"],
                        mapping={
                            "capability": doc["capability"],
                            "agent": doc["agent"],
                            "edition": doc["edition"],
                            "embedding": struct.pack("<4f", *doc["embedding"]),
                        },
                    )
                rows.append({"key": doc["id"], "status": ok})
            return {"value": rows}
        assert (
            parsed.path == "/indexes/agents/docs/search"
            and body["vectorFilterMode"] == "preFilter"
        )
        cap = body["filter"].split("'")[1]
        assert (
            body["filter"] == f"capability eq '{cap}' and edition eq '{self.revision}'"
        )
        q = body["vectorQueries"][0]
        assert (
            q["fields"] == "embedding"
            and q["k"] == body["top"]
            and q["kind"] == "vector"
        )
        response = self.client.execute_command(
            "FT.SEARCH",
            "utterances",
            f"(@capability:{{{cap}}} @edition:{{{self.revision}}})=>[KNN $k @embedding $q AS distance]",
            "PARAMS",
            4,
            "k",
            q["k"],
            "q",
            struct.pack("<4f", *q["vector"]),
            "SORTBY",
            "distance",
            "RETURN",
            2,
            "agent",
            "distance",
            "DIALECT",
            2,
        )
        rows = []
        for fields in response[2::2]:
            data = dict(zip(fields[::2], fields[1::2]))
            rows.append(
                {
                    "agent": data[b"agent"].decode(),
                    "@search.score": 1 / (1 + float(data[b"distance"])),
                }
            )
        return {"value": rows}


class HistoryContainer:
    """Cosmos conditional-write contract backed by Redis in the disposable drill."""

    def __init__(self, client):
        self.client = client
        self.conflict = False

    def read_item(self, key, partition_key):
        assert key == partition_key
        raw = self.client.get("turn:" + key)
        if raw is None:
            raise CosmosResourceNotFoundError()
        return json.loads(raw)

    def create_item(self, item):
        assert item["conversation"] == item["id"]
        if not self.client.set(
            "turn:" + item["id"],
            json.dumps(dict(item, _etag="1")),
            ex=item["ttl"],
            nx=True,
        ):
            raise CosmosResourceExistsError()

    def replace_item(self, key, item, etag, match_condition):
        assert match_condition.name == "IfNotModified"
        if self.conflict:
            self.conflict = False
            raise CosmosAccessConditionFailedError()
        original = self.read_item(key, key)
        assert original["_etag"] == etag
        self.client.set(
            "turn:" + key,
            json.dumps(dict(item, _etag=str(int(etag) + 1))),
            ex=item["ttl"],
        )


def run():
    distractors = [
        dict(
            EXAMPLES[0],
            id=f"archive-{i}",
            capability="archive",
            examples=[f"File record {i}."],
        )
        for i in range(240)
    ]
    agents = registry(EXAMPLES + distractors)
    revision = edition(agents)
    with vector_store() as db, model_fixture() as (server, model):
        adapter = RedisSearchTransport(db, revision)
        search = Search(
            FixtureCredential(), "local-search", "agents", revision, adapter
        )
        adapter.fail_upload = True
        try:
            publish(search, model, agents, "agents")
        except RuntimeError as error:
            assert "part" in str(error)
        else:
            raise AssertionError("Partial publication succeeded")
        adapter.fail_upload = False
        size = publish(search, model, agents, "agents")
        assert size == 248 and len(list(db.scan_iter("doc:*"))) == 248
        assert (
            publish(search, model, agents, "agents") == size
            and len(list(db.scan_iter("doc:*"))) == size
        )
        adapter.schema["fields"][-1]["dimensions"] = 8
        try:
            publish(search, model, agents, "agents")
        except ValueError:
            pass
        else:
            raise AssertionError("Incompatible index accepted")
        adapter.schema["fields"][-1]["dimensions"] = DIM

        container = HistoryContainer(db)
        memory = Conversation(container)
        router = Router(agents, search, model, memory)
        claims = dict(CLAIMS)
        api = TestClient(create_api(router, lambda: claims))
        conversation = str(uuid4())

        def turn(query, cap="inventory"):
            server.calls.clear()
            return api.post(
                "/turn",
                json={"query": query, "capability": cap, "conversation": conversation},
            )

        assert turn("direct").json() == {
            "agent": "inventory-primary",
            "selection": "direct",
            "attempts": 1,
            "answer": "Reviewed by catalog",
        }
        assert server.calls == ["embedding", "catalog"]
        container.conflict = True
        assert turn("ambiguous").json()["agent"] == "inventory-backup"
        assert server.calls == ["embedding", "selector", "catalog-secondary"] and set(
            server.choices
        ) == {"inventory-primary", "inventory-backup", "none"}
        server.choice = "shipment-tracking"
        assert turn("ambiguous").status_code == 422 and server.calls == [
            "embedding",
            "selector",
        ]
        assert turn("direct", "archive").status_code == 403 and not server.calls
        assert turn("direct", "shipping").status_code == 422
        assert turn("shipping", "shipping").json()["agent"] == "shipment-tracking"
        server.down = {"catalog"}
        assert turn("direct").json()["attempts"] == 2 and server.calls == [
            "embedding",
            "catalog",
            "catalog-secondary",
        ]
        server.down.add("catalog-secondary")
        before = memory.read(claims["oid"], conversation)
        assert turn("direct").status_code == 503 and server.calls == [
            "embedding",
            "catalog",
            "catalog-secondary",
        ]
        assert memory.read(claims["oid"], conversation) == before
        server.down.clear()
        for _ in range(3):
            assert turn("direct").is_success
        original = claims["oid"]
        claims["oid"] = str(uuid4())
        assert not memory.read(claims["oid"], conversation)
        assert (
            turn("shipping", "shipping").is_success
            and len(memory.read(claims["oid"], conversation)) == 2
        )
        assert (
            len(memory.read(original, conversation)) == 8
            and 0 < db.ttl("turn:" + memory.key(original, conversation)) <= 3600
        )
        print(
            json.dumps(
                {
                    "registered": len(agents),
                    "indexed": size,
                    "retrieval": "Redis HNSW cosine",
                    "direct": "inventory-primary",
                    "shortlist": "inventory-backup",
                    "outage_calls": 2,
                    "cross_capability": 403,
                    "unlisted_choice": 422,
                    "history_messages": 8,
                }
            )
        )


if __name__ == "__main__":
    run()
