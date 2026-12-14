# AI calls and token costs

**The two companion estimates remain blocked.** Both reference external model deployments. The [agent pool](../../../ai-ml/azure-ai-foundry-agent-baseline/agent-pool/agents.json) uses aliases, and [stock requests](../../../ai-ml/azure-ai-foundry-agent-baseline/stock-requests/terraform/main.tf) receives a deployment name. Neither establishes actual model versions, endpoint region, usage volume or effective price. No metered responses were found in the companion fixtures.

## Local routing experiment

From the repository root, run with Python 3.11 or later. The [script](ai_tokens.py) uses only the standard library and local files.

```sh
python scripts/cost-estimates/pilots/ai_tokens.py --demo
```

This executes the checked-in [Router](../../../ai-ml/azure-ai-foundry-agent-baseline/agent-pool/router.py) and agent registry with local doubles for search, models and memory. Two inventory candidates score 0.95 and 0.75 for direct routing or 0.95 and 0.94 for an ambiguous request. These synthetic inputs exercise specific branches. **The observed results are call sequences. All prices below use hypothetical token counts.**

| Trial | Observed attempts in order | Result | USD per 1,000 turns if failed calls use no tokens | USD per 1,000 turns if failed calls use full tokens |
|---|---|---|---:|---:|
| Direct match | Embedding, specialist | Answered | 5.50286 | 5.50286 |
| Ambiguous | Embedding, selector, specialist | Answered | 6.98786 | 6.98786 |
| Direct with first specialist unavailable | Embedding, two specialists | Answered | 5.50286 | 11.00286 |
| Ambiguous with first specialist unavailable | Embedding, selector, two specialists | Answered | 6.98786 | 12.48786 |
| Selector abstains | Embedding, selector | No match | 1.48786 | 1.48786 |
| Both specialists unavailable | Embedding, two specialists | Unavailable | 0.00286 | 11.00286 |

Each row assumes 1,000 identical turns. An embedding uses 20 input tokens, the selector uses 500 input and 10 output, and each specialist uses 1,000 input and 250 output. The selector therefore adds $1.485 per 1,000 ambiguous turns. The two failure assumptions show sensitivity only. Reconcile failed or retried calls with usage records before billing them. The experiment does not measure the real frequency of ambiguity or outage, the effect of history length, or model quality.

## How much text does the adapter send?

The separate [message measurement](message_sizes.py) exercises the actual [Foundry request builder](../../../ai-ml/azure-ai-foundry-agent-baseline/agent-pool/cloud.py) with an in-memory transport, the two inventory candidates, one fixed question and a synthetic four-turn history. It counts the visible text sent to each model, including the history serialized inside the selector message. For a direct match, omit the selector.

| Prior turns | Embedding input | Selector message content | Specialist message content |
|---:|---:|---:|---:|
| 0 | 10 | 101 | 36 |
| 1 | 10 | 136 | 50 |
| 2 | 10 | 169 | 61 |
| 3 | 10 | 207 | 77 |
| 4 | 10 | 245 | 93 |

Four prior turns added 201 chat input tokens across the selector and specialist. The direct path added 57. These counts exclude role framing, structured response schemas, output and any service-side changes. Use them to understand request growth. **Do not add them to the hypothetical charges above or treat them as metered usage.**

The optional measurement uses [tiktoken](https://github.com/openai/tiktoken/blob/main/tiktoken/model.py) with `o200k_base` for chat and `cl100k_base` for embeddings. Install it in a disposable environment. The first run may download the two public vocabularies. The synthetic messages stay local.

```sh
python -m pip install tiktoken==0.14.0
python scripts/cost-estimates/pilots/message_sizes.py
```

The [repository's model review](../../../ai-ml/MODEL_INVENTORY.md) identifies the GPT-4o default as a legacy example. Verify [retirement dates and deployment type](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirements) before relying on it. The presence of a regional retail price does not confirm that the deployment is available. Reprice any replacement model separately.

## Stock review and retry

A local exercise called [Specialists.advance](../../../ai-ml/azure-ai-foundry-agent-baseline/stock-requests/specialists.py) with an in-memory journal and simulated agent responses. The ordinary order reached approval after one intake and one review. With one simulated review outage, restarting at the saved plan produced one intake and two review attempts in total. The over-limit order was referred. Repeating the completed review stage made zero further model calls. The [companion test](../../../ai-ml/azure-ai-foundry-agent-baseline/stock-requests/tests/verify.py) also exercises the persisted handoff. These observations do not measure Cosmos DB resource units or Azure Container Apps runtime.

```sh
python scripts/cost-estimates/pilots/ai_tokens.py --usage scripts/cost-estimates/pilots/fixtures/ai-stock-synthetic.csv
```

The separate [illustrative CSV](fixtures/ai-stock-synthetic.csv) assumes 1,000 intake attempts and 1,100 review attempts in a month. The 2,000 calls with illustrative usage total 800,000 input and 100,000 output tokens, or **$3.30** at the example rates. The other 100 attempts are flagged and excluded. No actual retry rate was measured.

## Using an existing export

Prepare an aggregate CSV outside the repository. Preserve the fixture header exactly. Run the same `--usage` command with the private file path. The CLI reads totals and prints a JSON report without prompt text or user identifiers. It does not contact a service, modify published costs or extrapolate a partial period.

- Use one calendar month, one workload and one row per role. Set `Basis` to `Metered` only for reconciled export data, otherwise use `Synthetic`. Use `embedding`, `selector` and `specialist` for the pool or `intake` and `review` for stock. Only submitted roles contribute.
- Count each distinct backend attempt, including fallback and retry, once in `Attempts`. Count calls with reported usage in `MeteredCalls`. Supply summed `InputTokens` and `OutputTokens` for those calls. Leave out no known charges. Never multiply aggregate tokens by calls again. With no usage for an attempted role, enter zero metered calls and zero token totals. Its price stays null. A missing role is outside the subtotal.
- Confirm the [model deployment settings](../../../ai-ml/azure-ai-foundry-agent-baseline/terraform/variables.tf) in the actual environment. The regional `Standard` example uses `eastus2`, `gpt-4o` version `2024-11-20`, and `text-embedding-3-large` version `1`. Embedding output must be zero. Confirm [cached input](https://learn.microsoft.com/en-us/azure/foundry/openai/how-to/prompt-caching) is zero before entering `CachedInputTokens=0`. Unknown or nonzero cache usage, other models, regions or deployment types require a separate rate review. The [December 13, 2026 catalog](../../../catalog/cost-rates.csv) uses USD per 1,000 tokens of $0.00275 for chat input, $0.011 for chat output and $0.000143 for embeddings. The month labels the evidence. It does not select a different rate date.
- Use authorized, existing usage records. The [gateway query](../../../ai-ml/openai-apim-gateway/queries/usage.kql) groups [chat logs](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/apimanagementgatewayllmlog) by hour and deployment after deduplicating message chunks. Its client and deployment must uniquely identify the workload and role. Check `MissingOrZeroUsage` and verify cache and deployment settings separately. The [pool adapter](../../../ai-ml/azure-ai-foundry-agent-baseline/agent-pool/cloud.py) uses a direct Azure OpenAI endpoint. This gateway query alone cannot cover direct calls, [embeddings](https://learn.microsoft.com/en-us/azure/foundry/openai/how-to/embeddings) or the stock [Responses API](https://learn.microsoft.com/en-us/azure/foundry/openai/how-to/responses). Use the respective model usage records and avoid combining overlapping application and gateway counts.
- Include conversation history and retries in metered inputs. Reconcile publication embeddings separately from per-turn embeddings. Account for Search, Cosmos DB, containers, networking, logs and any other supporting services separately.
