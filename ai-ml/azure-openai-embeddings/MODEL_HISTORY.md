# Model History — azure-openai-embeddings

Tracks every model revision in this pattern. Do not edit previous entries.

---

## Rev A — Original (committed ~Sep 2026)

| Deployment | Model | Version |
|---|---|---|
| `text-embedding-ada-002` | `text-embedding-ada-002` | `2` |

---

## Rev B — Model update (2026-09-29)

| Deployment | Model | Version | Change | Reason |
|---|---|---|---|---|
| `text-embedding-3-large` | `text-embedding-3-large` | `1` | Replaced ada-002 v2 | ada-002 superseded; text-embedding-3-large has better quality at comparable cost |

**Reference:** `ai-ml/MODEL_INVENTORY.md` — Review 2026-09-29

## Rev C — December 8, 2026

The embedding model remains `text-embedding-3-large` version `1`. Preserve vector dimensions or rebuild the search index before changing the embedding model. [Regional options and retirement evidence](../MODEL_INVENTORY.md)
