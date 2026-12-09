# Azure OpenAI model inventory

Reviewed December 8, 2026 (Rev C). Recheck on March 29, 2027, ahead of the April retirements. The [component review](../catalog/component-lifecycle-review.md#azure-openai-model-pins) lists every active chat pin by file. The dates below apply to Azure public cloud base-model inference. Fine-tuned deployments and sovereign clouds have separate schedules. [Microsoft model retirement schedule](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule)

| Model and version | Checked-in use | Support and next action |
|---|---|---|
| `gpt-4o` `2024-11-20` | Eleven starters, including the retail personalization example | Legacy. Remaining applicable deployments retire April 14, 2027. Microsoft names `gpt-5.1` `2025-11-13` as the replacement. Some regional Standard offers have already retired. |
| `gpt-4o-mini` `2024-07-18` | Agent baseline compatibility default. The new-deployment input sample omits it. | Deprecated. New deployments require prior subscription eligibility. Remaining applicable deployments retire April 14, 2027. Microsoft lists no automatic successor. Evaluate a current small model, such as `gpt-5.4-mini` `2026-03-17`, on representative prompts. |
| `text-embedding-3-large` `1` | Seven starters | GA, retirement currently listed for February 9, 2028. The schedule names no successor. The default output is 3,072 dimensions. A change of embedding model or dimensions requires re-embedding and an index migration. |

## Choosing the next deployment

The starters use regional Standard capacity. A different model, region or Global/Data Zone SKU can change processing geography, cost and quota. Confirm the approved region/SKU and workload requirements before updating this default across the repository. Maintain the current model and deployment name during the transition. Deploy a second model with a different deployment name, test prompt compatibility, retrieval quality, safety behavior, latency and cost, then switch the client and retain the existing deployment for rollback. [Azure model availability by deployment type and region](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure-region-availability?pivots=standard)

The catalog now includes newer GA options in the GPT-5 family. For workloads using Chat Completions, check supported request parameters and token limits before choosing a reasoning model. The dated version and regional SKU must be explicitly verified for a destination subscription. Preserve embedding dimensions across document ingestion and queries. [Microsoft reasoning model guidance](https://learn.microsoft.com/en-us/azure/foundry/openai/how-to/reasoning)

## Review procedure

Check the retirement schedule and regional matrices, inspect the actual model deployment in each Terraform and Bicep entry point, and compare the example parameter files and application deployment names. Record workload-specific changes and any deliberate retention in each starter's `MODEL_HISTORY.md`. For a replacement, measure the application against both deployments before switching callers.

## Prior review

### Rev B — completed 2026-09-29

#### High Priority (retired or retiring soon)
- [x] `ai-search-vector-rag` — `gpt-4` 0613 → `gpt-4o 2024-11-20`; `text-embedding-ada-002` → `text-embedding-3-large`
- [x] `openai-apim-gateway` — `gpt-4` 0613 → `gpt-4o 2024-11-20`
- [x] `azure-openai-chat-baseline` — deployment name + variable default updated; embedding → `text-embedding-3-large`
- [x] `azure-openai-embeddings` — `text-embedding-ada-002` → `text-embedding-3-large`

#### Medium Priority (version needs pinning / upgrade)
- [x] `azure-ai-foundry-rag` — `gpt-4o 2024-05-13` → `2024-11-20`; `text-embedding-ada-002` → `text-embedding-3-large`
- [x] `azure-ai-foundry-agent-baseline` — `gpt-4o 2024-05-13` → `2024-11-20`; `text-embedding-ada-002` → `text-embedding-3-large`
- [x] `aks-azure-ai-foundry` — `gpt-4o 2024-05-13` → `2024-11-20`; `text-embedding-ada-002` → `text-embedding-3-large`
- [x] `ai-content-safety` — pinned `gpt-4o` to `2024-11-20`
- [x] `openai-assistants` — already current; MODEL_HISTORY.md added
- [x] `multimodal-vision-language` — already current; MODEL_HISTORY.md added
