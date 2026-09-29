# Azure OpenAI Model Inventory

**Last reviewed:** 2026-09-29  
**Next review due:** 2027-03-29 (6-month cadence)  
**Reference:** [Azure OpenAI models](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/models)  
**Retirement notices:** [Azure OpenAI retirements](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/model-retirements)

---

## Models Currently Used in This Repo

| Model | Version | Used In | Status | Recommended Replacement |
|---|---|---|---|---|
| `gpt-4` | (unversioned) | `ai-search-vector-rag`, `openai-apim-gateway`, `azure-openai-chat-baseline` | ⚠️ **Legacy** — `gpt-4` 0613 retired Nov 2025 | `gpt-4o` `2024-11-20` |
| `gpt-4o` | `2024-05-13` | `azure-ai-foundry-rag`, `azure-ai-foundry-agent-baseline`, `aks-azure-ai-foundry` | ⚠️ **Check** — `2024-05-13` retires Dec 2025; `2024-11-20` is current | `gpt-4o` `2024-11-20` |
| `gpt-4o` | (unversioned) | `ai-content-safety`, `openai-assistants`, `multimodal-vision-language` | ✅ OK — uses latest by default; pin to `2024-11-20` for stability | Pin to `2024-11-20` |
| `gpt-4o-mini` | `2024-07-18` | `azure-ai-foundry-agent-baseline` | ✅ Current | — |
| `text-embedding-ada-002` | `2` | `azure-openai-embeddings`, `ai-search-vector-rag`, `azure-ai-foundry-rag`, `azure-ai-foundry-agent-baseline`, `aks-azure-ai-foundry`, `azure-openai-chat-baseline` | ⚠️ **Legacy** — superseded by `text-embedding-3-*` | `text-embedding-3-large` |
| `text-embedding-3-large` | (latest) | `openai-assistants`, `azure-openai-chat-baseline` (bicep) | ✅ Current | — |

---

## Recommended Models (as of review date)

### Chat / Reasoning

| Use Case | Recommended Model | Version | Notes |
|---|---|---|---|
| General chat, RAG, agents | `gpt-4o` | `2024-11-20` | Flagship multimodal; best price/performance |
| Cost-sensitive / high-volume | `gpt-4o-mini` | `2024-07-18` | 15× cheaper than gpt-4o, good for simple tasks |
| Complex reasoning / coding | `o3-mini` | latest | o-series reasoning model; higher latency |
| Batch / offline workloads | `gpt-4o` (batch API) | `2024-11-20` | 50% cost reduction via Batch API |

### Embeddings

| Use Case | Recommended Model | Version | Notes |
|---|---|---|---|
| General vector search / RAG | `text-embedding-3-large` | `1` | Best quality; 3072 dims (reducible) |
| Cost-sensitive / high-volume | `text-embedding-3-small` | `1` | 5× cheaper, 1536 dims, still beats ada-002 |
| Legacy (do not use for new) | `text-embedding-ada-002` | `2` | Retired path; still works but superseded |

### Other

| Use Case | Recommended Model | Version | Notes |
|---|---|---|---|
| Image generation | `dall-e-3` | `3.0` | Current DALL-E generation |
| Speech-to-text | `whisper` | `001` | Audio transcription |

---

## Known Retirement Dates

| Model | Version | Retirement Date | Notes |
|---|---|---|---|
| `gpt-4` | `0314` | Retired | Replaced by gpt-4 0613 then gpt-4o |
| `gpt-4` | `0613` | Nov 2025 | Update any hardcoded `gpt-4` without version |
| `gpt-4-32k` | all | Nov 2025 | Use `gpt-4o` instead |
| `gpt-35-turbo` | `0301` | Retired | — |
| `gpt-35-turbo` | `0613` | Feb 2025 | Replaced by `gpt-4o-mini` |
| `gpt-4o` | `2024-05-13` | Dec 2025 | Upgrade to `2024-11-20` |
| `text-embedding-ada-002` | `2` | No announced date yet | Still available; migration recommended |

---

## Patterns Needing Model Updates

The following patterns have model references that should be updated at next review:

### High Priority (retired or retiring soon)
- [ ] `ai-search-vector-rag` — `gpt-4` (unversioned) → `gpt-4o 2024-11-20`; `text-embedding-ada-002` → `text-embedding-3-large`
- [ ] `openai-apim-gateway` — `gpt-4` (unversioned) → `gpt-4o 2024-11-20`
- [ ] `azure-openai-chat-baseline` — `gpt-4` in `openai.tf` → `gpt-4o 2024-11-20`; `text-embedding-ada-002` default → `text-embedding-3-large`
- [ ] `azure-openai-embeddings` — `text-embedding-ada-002` → `text-embedding-3-large`

### Medium Priority (version needs pinning / upgrade)
- [ ] `azure-ai-foundry-rag` — `gpt-4o 2024-05-13` → `2024-11-20`; `text-embedding-ada-002` → `text-embedding-3-large`
- [ ] `azure-ai-foundry-agent-baseline` — `gpt-4o 2024-05-13` → `2024-11-20`; `text-embedding-ada-002` → `text-embedding-3-large`
- [ ] `aks-azure-ai-foundry` — `gpt-4o 2024-05-13` → `2024-11-20`; `text-embedding-ada-002` → `text-embedding-3-large`
- [ ] `ai-content-safety` — pin `gpt-4o` to `2024-11-20`
- [ ] `openai-assistants` — pin `gpt-4o` to `2024-11-20`
- [ ] `multimodal-vision-language` — pin `gpt-4o` to `2024-11-20`

---

## Review Process

At each 6-month review:

1. Check [Azure OpenAI model retirements](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/model-retirements) for any newly announced retirements
2. Check [Azure OpenAI models](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/models) for new model families and recommended versions
3. Update the **Recommended Models** table above
4. Update the **Known Retirement Dates** table
5. Work through the **Patterns Needing Model Updates** checklist — for each:
   - Update `main.tf` model name/version
   - Update `bicep/main.bicep` model name/version
   - Mark the checkbox done
   - Commit with message: `fix: update model versions in <pattern> per MODEL_INVENTORY review`
6. Update **Last reviewed** and **Next review due** dates at the top of this file
7. Commit this file with message: `docs: model inventory review YYYY-MM-DD`
