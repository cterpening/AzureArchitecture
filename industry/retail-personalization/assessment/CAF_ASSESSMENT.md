# CAF Assessment — Retail Personalization

**Last assessed:** 2026-10-02
**Pattern:** `industry/retail-personalization/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 13/24 total checks passed (~54%)

---

## Reliability

### ✅ Compliant
- `azurerm_cosmosdb_account` with `consistency_level = "Session"` and `geo_location` block — single-region but structured for geo-expansion
- `azurerm_cognitive_account.openai` is a managed platform with built-in HA

### ❌ Gaps
- `azurerm_cosmosdb_account` has only one `geo_location` (primary) — no secondary region failover configured
- `azurerm_search_service` has `replica_count = 1` and `partition_count = 1` — no redundancy for AI Search queries
- No SLA-backed configuration for `azurerm_cognitive_deployment.gpt4o` (Standard scale type has no reserved capacity)

---

## Security

### ✅ Compliant
- `azurerm_cognitive_account.openai` has `identity { type = "SystemAssigned" }` — managed identity for downstream access
- `azurerm_cosmosdb_account` has `identity { type = "SystemAssigned" }`
- `azurerm_search_service` has `identity { type = "SystemAssigned" }`

### ❌ Gaps
- `azurerm_cognitive_account.openai` has `network_acls { default_action = "Allow" }` — publicly accessible; should restrict to specific subnets or use private endpoint
- No private endpoints for OpenAI, AI Search, or Cosmos DB
- No customer-managed key encryption for any data store; Cosmos DB and Search hold potentially sensitive user preference data (`DataClassification = "Internal"`)

---

## Cost Optimization

### ✅ Compliant
- `azurerm_cosmosdb_sql_container.user_preferences` uses manual throughput of 400 RU/s — minimum provisioning; appropriate for dev/test

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- `azurerm_cognitive_deployment.gpt4o` uses `scale { type = "Standard" }` with no token-per-minute (TPM) limit — uncontrolled OpenAI cost exposure
- `azurerm_search_service` on `standard` SKU with no cost cap or scale-in policy

---

## Operational Excellence

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting.cosmosdb` captures `DataPlaneRequests`, `QueryRuntimeStatistics`, and `AllMetrics`
- `azurerm_log_analytics_workspace` deployed with configurable `retention_in_days`
- Consistent tagging: `DataClassification = "Internal"` across all resources
- Input variables validated (project_name regex, environment enum)

### ❌ Gaps
- No diagnostic setting for `azurerm_cognitive_account.openai` or `azurerm_search_service` — AI service usage not observable

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_cognitive_deployment.gpt4o` on `gpt-4o` version `2024-11-20` — latest available model for quality/cost balance
- `azurerm_cosmosdb_sql_container.user_preferences` uses `/userId` partition key — appropriate for per-user recommendation queries
- `azurerm_search_service` on `standard` SKU supports semantic ranking for personalized search

### ❌ Gaps
- `azurerm_search_service` has `replica_count = 1` — no horizontal read scaling; high-traffic personalization queries may saturate single replica

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | OpenAI cost cap | Set TPM quota limit on `azurerm_cognitive_deployment.gpt4o` via `scale.capacity` parameter | [ ] |
| High | OpenAI public access | Set `network_acls.default_action = "Deny"` and add private endpoint for OpenAI | [ ] |
| High | No private endpoints | Add private endpoints for Cosmos DB and AI Search | [ ] |
| Medium | Cosmos DB geo-redundancy | Add secondary `geo_location` block with `failover_priority = 1` | [ ] |
| Medium | AI Search replicas | Increase `replica_count` to ≥2 for production SLA | [ ] |
| Medium | No OpenAI diagnostics | Add `azurerm_monitor_diagnostic_setting` for `azurerm_cognitive_account.openai` | [ ] |
| Low | No CMK | Add customer-managed key for Cosmos DB encryption at rest | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~54% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

Pattern deploys Azure OpenAI (gpt-4o), Azure AI Search, Cosmos DB, and Log Analytics for a retail personalization engine. The most significant risk is unbounded OpenAI cost exposure — `scale.capacity` (TPM) is not set. For production, set an explicit TPM limit and add a consumption budget. The `azurerm_cognitive_account.openai` `network_acls.default_action = "Allow"` means the OpenAI endpoint is reachable from the public internet without additional network controls.
