# Azure OpenAI model inventory

Reviewed December 9, 2026. The next quarterly review is March 29, 2027. Dates below apply to Azure public cloud base-model inference. Fine-tuned deployments and sovereign clouds have separate schedules. [Pins by starter](../catalog/component-lifecycle-review.md#azure-openai-model-pins) · [Microsoft model retirement schedule](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule)

| Model and version | Checked-in use | Support and next action |
|---|---|---|
| `gpt-5.1` `2025-11-13` | Default for [multimodal vision](multimodal-vision-language/README.md#suggested-model-replacement) and [basic Foundry chat](basic-foundry-chat/README.md) | Suggested GPT-4o replacement for the vision starter. Supports text and image input. Microsoft lists retirement on July 13, 2027. |
| `gpt-4o` `2024-11-20` | Ten starters retain this default, including retail personalization. Existing vision deployments can select it explicitly. | Legacy. Remaining applicable deployments retire April 14, 2027. Microsoft names `gpt-5.1` `2025-11-13` as the replacement. Some regional Standard offers have already retired. |
| `gpt-4o-mini` `2024-07-18` | Agent baseline compatibility default. The new-deployment input sample omits it. | Deprecated. New deployments require prior subscription eligibility. Remaining applicable deployments retire April 14, 2027. Microsoft lists no automatic successor. The regional table has no GPT-5.4-mini entry. Include GPT-5.1 in the regional quality and cost comparison before replacing this small model. |
| `text-embedding-3-large` `1` | Seven starters | GA, retirement currently listed for February 9, 2028. The schedule names no successor. The default output is 3,072 dimensions. A change of embedding model or dimensions requires re-embedding and an index migration. |

## Quarterly review

Review the inventory every three months. Prefer a suggested model with more than six months of published support remaining for the starter’s region and deployment type. When a deployed version reaches six months before retirement, begin testing an available successor. Promote it after it passes the workload checks. A new review can also confirm the existing selection.

GPT-4o is already inside that window. For GPT-5.1 the six-month point is **January 13, 2027**. At the **March 29, 2027** review, check both model versions against Microsoft’s current schedule and regional offers. Record the versions, deployment names, available quota, representative inputs, quality, latency and token cost. For the vision starter, include an image description and a document with small text. [Regional Standard availability](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure-region-availability?pivots=standard#standardregional) · [Model review issue template](../.github/ISSUE_TEMPLATE/model-update.md)

## December 8 regional comparison

On December 8, 2026 we checked the published retirement schedule and the **Standard/Regional** table against the Terraform defaults. Three of the eleven chat starters default to East US and eight default to East US 2. Both regions list GPT-5.1 version `2025-11-13` and text-embedding-3-large version `1`. GPT-5.1 is the named GPT-4o successor and has a published retirement date of July 13, 2027. GPT-4o-mini has no named successor. GPT-5.4-mini is absent from this deployment type in both regions. The selected local comparison keeps the existing region and SKU and leaves the embedding model and index dimensions unchanged. [Regional availability](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure-region-availability?pivots=standard#standardregional) · [Retirement schedule](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule)

The Flask sample now distinguishes the model ID from its Azure deployment alias. A loopback test sends the same grounded returns-policy question through the real SDK using both request formats. It verifies prompt assembly, the returned citation and that the GPT-5.1 request uses `max_completion_tokens` without a sampling override. The server supplies a fixture response. Model quality, latency, token usage, price, and subscription quota require an operator-approved inference test. No candidate deployments or inference calls were made. [Local test](azure-openai-chat-baseline/examples/tests/test_chat.py) · [Microsoft reasoning model parameters](https://learn.microsoft.com/en-us/azure/foundry/openai/how-to/reasoning)

For workloads using retrieval, include representative grounded, missing-evidence and multi-turn requests in the comparison.

## Choosing the next deployment

The starters use regional Standard capacity. A different model, region or Global/Data Zone SKU can change processing geography, cost and quota. Confirm the approved region/SKU and workload requirements before updating this default across the repository. Maintain the current model and deployment name during the transition. Deploy a second model with a different deployment name, test prompt compatibility, retrieval quality, safety behavior, latency and cost, then switch the client and retain the existing deployment for rollback. [Azure model availability by deployment type and region](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure-region-availability?pivots=standard)

The catalog now includes newer GA options in the GPT-5 family. For workloads using Chat Completions, check supported request parameters and token limits before choosing a reasoning model. The dated version and regional SKU must be explicitly verified for a destination subscription. Preserve embedding dimensions across document ingestion and queries. [Microsoft reasoning model guidance](https://learn.microsoft.com/en-us/azure/foundry/openai/how-to/reasoning)

## December 9 starter changes

The multimodal vision starter now defaults to GPT-5.1 and exposes the model ID, version and client deployment name in all four implementations. Its original `gpt-4o` alias still resolves to the configured deployment. Existing users can pin the previous model while evaluating the suggested replacement. [Vision migration guide](multimodal-vision-language/README.md#existing-deployments) · [Version history](multimodal-vision-language/MODEL_HISTORY.md)

The [basic Foundry chat starter](basic-foundry-chat/README.md) uses GPT-5.1 version `2025-11-13`, regional Standard, East US 2 and capacity 10 in its local examples. The [gateway](openai-apim-gateway/README.md) can stage a separate candidate deployment and route a selected subscription to it while retaining the original public alias. Its local tests cover promotion and rollback. Regional quota, response quality on the intended workload and cost remain inputs to a production rollout.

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
