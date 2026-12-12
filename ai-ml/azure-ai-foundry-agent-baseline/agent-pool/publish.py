"""Publish a new, independently addressable set of registered agent utterances."""

import argparse
import hashlib
import json
from pathlib import Path
from urllib.error import HTTPError

from cloud import Foundry, Search, edition
from router import registry


def definition(name, dim):
    return {
        "name": name,
        "fields": [
            {"name": "id", "type": "Edm.String", "key": True},
            {"name": "agent", "type": "Edm.String", "filterable": True},
            {"name": "capability", "type": "Edm.String", "filterable": True},
            {"name": "edition", "type": "Edm.String", "filterable": True},
            {
                "name": "embedding",
                "type": "Collection(Edm.Single)",
                "searchable": True,
                "dimensions": dim,
                "vectorSearchProfile": "agent-cosine",
            },
        ],
        "vectorSearch": {
            "profiles": [{"name": "agent-cosine", "algorithm": "neighbors"}],
            "algorithms": [
                {
                    "name": "neighbors",
                    "kind": "hnsw",
                    "hnswParameters": {"metric": "cosine"},
                }
            ],
        },
    }


def publish(search, model, agents, index):
    expected = definition(index, model.dimensions)
    try:
        active = search.call("", method="GET")
    except HTTPError as error:
        if error.code != 404:
            raise
        try:
            search.call("", expected, "PUT", {"If-None-Match": "*"})
        except HTTPError as race:
            if race.code not in {409, 412}:
                raise
        active = search.call("", method="GET")
    fields = {f["name"]: f for f in active["fields"]}
    for f in expected["fields"]:
        if any(fields.get(f["name"], {}).get(k) != v for k, v in f.items()):
            raise ValueError("Existing Azure AI Search index is incompatible.")
    profiles = {p["name"]: p["algorithm"] for p in active["vectorSearch"]["profiles"]}
    algorithms = {a["name"]: a for a in active["vectorSearch"]["algorithms"]}
    alg = algorithms.get(profiles.get("agent-cosine"), {})
    if (
        alg.get("kind") != "hnsw"
        or alg.get("hnswParameters", {}).get("metric") != "cosine"
    ):
        raise ValueError("Existing index must use a cosine HNSW profile.")
    pending = []
    count = 0

    def send():
        result = search.call("/docs/index", {"value": pending})
        if (
            len(result["value"]) != len(pending)
            or {r["key"] for r in result["value"]} != {r["id"] for r in pending}
            or not all(r["status"] is True for r in result["value"])
        ):
            raise RuntimeError(
                "Only part of the catalog was indexed. Rerun the same publication."
            )
        pending.clear()

    for entry in agents.values():
        for utterance in entry["examples"]:
            key = hashlib.sha256(
                (search.revision + "|" + entry["id"] + "|" + utterance).encode()
            ).hexdigest()
            pending.append(
                {
                    "@search.action": "upload",
                    "id": key,
                    "agent": entry["id"],
                    "capability": entry["capability"],
                    "edition": search.revision,
                    "embedding": model.embed(utterance),
                }
            )
            count += 1
            if len(pending) == 50:
                send()
    if pending:
        send()
    return count


def main():
    from azure.identity import DefaultAzureCredential

    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument(
        "--catalog", type=Path, default=Path(__file__).with_name("agents.json")
    )
    for name in ("search", "index", "openai", "embedding"):
        p.add_argument("--" + name, required=True)
    p.add_argument("--dimensions", type=int, default=256)
    a = p.parse_args()
    agents = registry(json.loads(a.catalog.read_text()))
    with DefaultAzureCredential() as credential:
        s = Search(credential, a.search, a.index, edition(agents))
        f = Foundry(credential, a.openai, a.embedding, "", a.dimensions)
        print(
            json.dumps(
                {"indexed": publish(s, f, agents, a.index), "edition": s.revision}
            )
        )


if __name__ == "__main__":
    main()
