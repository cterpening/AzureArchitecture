# Model History — azure-openai-chat-baseline

Tracks every model revision in this pattern. Do not edit previous entries.

---

## Rev A — Original (committed ~Sep 2026)

| Deployment | Model | Version | Notes |
|---|---|---|---|
| `gpt-4` | `gpt-4` (via var) | `0613` (hardcoded in openai.tf) | Variable-driven; default was `gpt-4o` in variables.tf but deployment name was `gpt-4` |
| `text-embedding-ada-002` | `text-embedding-ada-002` (via var) | `2` | Default in variables.tf |

---

## Rev B — Model update (2026-09-29)

| Deployment | Model | Version | Change | Reason |
|---|---|---|---|---|
| `gpt-4o` | `gpt-4o` (via var) | `2024-11-20` (default) | Renamed deployment, updated variable default | gpt-4 0613 retired Nov 2025; deployment name aligned to model |
| `text-embedding-3-large` | `text-embedding-3-large` (via var) | `1` (default) | Replaced ada-002 default | ada-002 superseded; 3-large is current recommended |

**Reference:** `ai-ml/MODEL_INVENTORY.md` — Review 2026-09-29

## Rev C — December 8, 2026

The starter retains `gpt-4o` `2024-11-20` under its existing deployment contract. Microsoft lists the remaining applicable offerings for retirement on April 14, 2027. Evaluate its named successor against the required region and SKU before switching traffic. The embedding model remains `text-embedding-3-large` version `1`. Preserve vector dimensions or rebuild the search index before changing the embedding model. [Regional options and retirement evidence](../MODEL_INVENTORY.md)

The early March review used the existing East US regional Standard configuration for a GPT-5.1 comparison. The mock plans verified the model and deployment alias, and a local SDK test exercised both request formats. Quota, representative model output and cost still require a live subscription. [December comparison](../MODEL_INVENTORY.md#early-review-of-the-march-2027-decision)
