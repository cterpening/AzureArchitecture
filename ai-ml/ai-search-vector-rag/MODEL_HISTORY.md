# Model History — ai-search-vector-rag

Tracks every model revision in this pattern. When models are updated, a new entry is added here. Do not edit previous entries.

---

## Rev A — Original (committed ~Sep 2026)

| Deployment | Model | Version | Notes |
|---|---|---|---|
| `text-embedding-ada-002` | `text-embedding-ada-002` | `2` | Original embedding model |
| `gpt-4` | `gpt-4` | `0613` | Original chat/completion model |

**Reason for original choice:** First available GPT-4 and ada-002 at time of authoring.

---

## Rev B — Model update (2026-09-29)

| Deployment | Model | Version | Change | Reason |
|---|---|---|---|---|
| `text-embedding-3-large` | `text-embedding-3-large` | `1` | Replaced `text-embedding-ada-002` v2 | ada-002 superseded; 3-large has better quality at lower cost per token |
| `gpt-4o` | `gpt-4o` | `2024-11-20` | Replaced `gpt-4` 0613 | gpt-4 0613 retired Nov 2025; gpt-4o is the current flagship |

**Reference:** `ai-ml/MODEL_INVENTORY.md` — Review 2026-09-29

---

_Next revision (Rev C) due when MODEL_INVENTORY.md review flags new recommended versions._

## Rev C — December 8, 2026

The starter retains `gpt-4o` `2024-11-20` under its existing deployment contract. Microsoft lists the remaining applicable offerings for retirement on April 14, 2027. Evaluate its named successor against the required region and SKU before switching traffic. The embedding model remains `text-embedding-3-large` version `1`. Preserve vector dimensions or rebuild the search index before changing the embedding model. [Regional options and retirement evidence](../MODEL_INVENTORY.md)
