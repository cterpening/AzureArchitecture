# Model History — azure-ai-foundry-agent-baseline

Tracks every model revision. Do not edit previous entries.

---

## Rev A — Original (committed ~Sep 2026)

| Deployment | Model | Version |
|---|---|---|
| `gpt-4o` | `gpt-4o` | `2024-05-13` |
| `gpt-4o-mini` | `gpt-4o-mini` | `2024-07-18` |
| `text-embedding-ada-002` | `text-embedding-ada-002` | `2` |

---

## Rev B — Model update (2026-09-29)

| Deployment | Model | Version | Change | Reason |
|---|---|---|---|---|
| `gpt-4o` | `gpt-4o` | `2024-11-20` | Version bump | `2024-05-13` retiring Dec 2025 |
| `gpt-4o-mini` | `gpt-4o-mini` | `2024-07-18` | No change | Still current |
| `text-embedding-3-large` | `text-embedding-3-large` | `1` | Replaced ada-002 | ada-002 superseded |

**Reference:** `ai-ml/MODEL_INVENTORY.md` — Review 2026-09-29

## Rev C — December 8, 2026

The starter retains `gpt-4o` `2024-11-20` under its existing deployment contract. Microsoft lists the remaining applicable offerings for retirement on April 14, 2027. Evaluate its named successor against the required region and SKU before switching traffic. The optional small-model deployment requires prior subscription eligibility. New-deployment sample inputs omit it. The embedding model remains `text-embedding-3-large` version `1`. Preserve vector dimensions or rebuild the search index before changing the embedding model. [Regional options and retirement evidence](../MODEL_INVENTORY.md)

Correction to the Rev B timing above. Regional Standard `gpt-4o` `2024-05-13` retired March 31, 2026. Microsoft lists January 14, 2027 for remaining applicable public-cloud offerings. [Microsoft retirement schedule, footnote 2](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule)
