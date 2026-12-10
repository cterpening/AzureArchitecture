# Model History — multimodal-vision-language

Tracks every model revision. Do not edit previous entries.

---

## Rev A — Original (committed ~Sep 2026)

| Deployment | Model | Version |
|---|---|---|
| `gpt-4o` | `gpt-4o` | `2024-11-20` |

*This pattern was authored with current models — no changes needed at Rev B review.*

---

## Rev B — Model review (2026-09-29)

No changes required. All models already current at time of review.

**Reference:** `ai-ml/MODEL_INVENTORY.md` — Review 2026-09-29

## Rev C — December 8, 2026

The starter retains `gpt-4o` `2024-11-20` under its existing deployment contract. Microsoft lists the remaining applicable offerings for retirement on April 14, 2027. Evaluate its named successor against the required region and SKU before switching traffic. [Regional options and retirement evidence](../MODEL_INVENTORY.md)

## Rev D — December 9, 2026

The native and Azure Verified Modules variants of Terraform and Bicep now default to `gpt-5.1` version `2025-11-13`, the **suggested replacement** for `gpt-4o` version `2024-11-20`. Regional Standard in East US and capacity 10 remain the defaults. The client-facing deployment name still defaults to `gpt-4o`. Each variant exposes the model, version and deployment name as separate inputs. [Configuration and migration examples](README.md)

Local tests cover the new default, an explicit prior model pin and a custom deployment name. A production switch requires available quota and a comparison on representative text and images, including quality, latency and inference cost. The next quarterly checkpoint is March 29, 2027. Microsoft lists April 14, 2027 for the remaining applicable GPT-4o offerings and July 13, 2027 for GPT-5.1. [Repository model review](../MODEL_INVENTORY.md) · [Microsoft retirement schedule](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule#azure-openai)
