"""Count visible text tokens in local agent-pool requests with zero to four prior turns."""

import json
import runpy
import sys
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

POOL = Path(__file__).resolve().parents[3] / "ai-ml/azure-ai-foundry-agent-baseline/agent-pool"
HISTORY = (
    ("Which part are we discussing?", "The sample item is PART-101."),
    ("Which warehouse?", "Use the north warehouse for this example."),
    ("What is safety stock?", "It is extra inventory held against demand or supply variation."),
    ("Do we have a stock count?", "No stock count was provided in this conversation."),
)
QUERY = "How can I check available units for that item?"


def measure(chat, embedding):
    """Capture the real adapter bodies in memory. No model, credentials or network needed."""
    agents = json.loads((POOL / "agents.json").read_text(encoding="utf-8"))
    candidates = [entry for entry in agents if entry["capability"] == "inventory"]
    specialist = next(entry for entry in candidates if entry["id"] == "inventory-primary")
    router = SimpleNamespace(**runpy.run_path(str(POOL / "router.py")))
    with patch.dict(sys.modules, {"router": router}):
        adapter = runpy.run_path(str(POOL / "cloud.py"))["Foundry"]

    def transport(url, _token, body):
        if url.endswith("/embeddings"):
            counts["embedding"] = len(embedding.encode_ordinary(body["input"]))
            return {"data": [{"embedding": [0]}]}
        selector = body["model"] == "selector"
        key = "selector" if selector else "specialist"
        counts[key] = sum(len(chat.encode_ordinary(m["content"])) for m in body["messages"])
        content = json.dumps({"id": specialist["id"]}) if selector else "local fixture"
        return {"choices": [{"message": {"content": content}}]}

    credential = SimpleNamespace(get_token=lambda *_: SimpleNamespace(token="local"))
    model = adapter(credential, "offline", "embedding", "selector", 1, transport=transport)
    history = []
    results = []
    for turns in range(len(HISTORY) + 1):
        counts = {}
        model.embed(QUERY)
        model.select(QUERY, history, candidates)
        model.invoke(specialist, QUERY, history)
        results.append({"priorTurns": turns, **counts})
        if turns < len(HISTORY):
            question, answer = HISTORY[turns]
            history.extend(
                [{"role": "user", "content": question}, {"role": "assistant", "content": answer}]
            )
    return {
        "scope": "Synthetic text content only. Excludes chat framing, response schema and outputs.",
        "chatEncoding": chat.name,
        "embeddingEncoding": embedding.name,
        "inputTokensByCall": results,
    }


if __name__ == "__main__":
    import tiktoken

    print(
        json.dumps(
            measure(tiktoken.get_encoding("o200k_base"), tiktoken.get_encoding("cl100k_base")),
            indent=2,
        )
    )
