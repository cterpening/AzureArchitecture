# Model History — openai-assistants

Tracks every model revision. Do not edit previous entries.

---

## Rev A — Original (committed ~Sep 2026)

| Deployment | Model | Version |
|---|---|---|
| `gpt-4o` | `gpt-4o` | `2024-11-20` |
| `text-embedding-3-large` | `text-embedding-3-large` | `1` |

*This pattern was authored with current models — no changes needed at Rev B review.*

---

## Rev B — Model review (2026-09-29)

No changes required. All models already current at time of review.

**Reference:** `ai-ml/MODEL_INVENTORY.md` — Review 2026-09-29

## Rev C — December 8, 2026

The starter retains `gpt-4o` `2024-11-20` under its existing deployment contract. Microsoft lists the remaining applicable offerings for retirement on April 14, 2027. Evaluate its named successor against the required region and SKU before switching traffic. The embedding model remains `text-embedding-3-large` version `1`. Preserve vector dimensions or rebuild the search index before changing the embedding model. [Regional options and retirement evidence](../MODEL_INVENTORY.md)
