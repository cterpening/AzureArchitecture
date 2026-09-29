# CAF Assessment — Azure OpenAI Chat Baseline

**Last assessed:** 2026-09-29
**Pattern:** `ai-ml/azure-openai-chat-baseline/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-openai-e2e-chat
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 5/8 |
| Security | ✅ Compliant | 7/8 |
| Cost Optimization | ⚠️ Partial | 4/7 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ⚠️ Partial | 4/6 |

**Overall:** ⚠️ Partial — 26/36 checks passed (~72%)

---

## Reliability

### ✅ Compliant
- Private endpoints for OpenAI account (conditional, `enable_private_endpoints`)
- Log Analytics workspace connected for diagnostics
- Key Vault for secret management
- Multiple deployment slots via variables
- NSG on subnets when private endpoints enabled

### ❌ Gaps
- No availability zone configuration on App Service or supporting resources
- No auto-scaling rules for App Service Plan (fixed SKU)
- No geo-redundant OpenAI deployment across regions (single region)

---

## Security

### ✅ Compliant
- System-assigned managed identity on all compute resources
- RBAC role assignments for OpenAI, Key Vault, Storage
- Private endpoints available (variable-gated)
- Network ACLs on OpenAI account (Deny when private endpoints enabled)
- Key Vault with RBAC authorization mode
- Diagnostic settings in `monitoring.tf`
- All 6 mandatory CAF tags present with defaults

### ❌ Gaps
- No customer-managed key (CMK) for OpenAI or Storage encryption — acceptable for sandbox, document for production

---

## Cost Optimization

### ✅ Compliant
- OpenAI capacity configurable via `gpt_deployment_capacity` / `embedding_deployment_capacity` variables
- Standard SKU used (not premium by default)
- App Service Plan SKU variable-driven
- Log Analytics retention configurable

### ❌ Gaps
- No Azure Monitor budget alert or cost alert configured
- No autoscale to scale down App Service during low traffic
- No token-rate monitoring / quota alert on OpenAI deployment

---

## Operational Excellence

### ✅ Compliant
- Comprehensive `monitoring.tf` with diagnostic settings
- Application Insights integrated
- Log Analytics workspace dedicated to workload
- Variables well-documented with descriptions
- `ARCHITECTURE.md` and `README.md` present

### ❌ Gaps
- No alert rules defined (only diagnostics sink — no action on anomalies)

---

## Performance Efficiency

### ✅ Compliant
- OpenAI capacity (TPM) configurable
- App Service Plan SKU configurable
- Redis Cache included for response caching

### ❌ Gaps
- No autoscale policy on App Service Plan
- No CDN/Front Door for global latency reduction
- No load testing configuration

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget/cost alert | Add `azurerm_consumption_budget_resource_group` with 80%/100% thresholds |
| High | No monitor alert rules | Add `azurerm_monitor_metric_alert` for App Service HTTP 5xx and OpenAI throttling |
| Medium | No autoscale | Add `azurerm_monitor_autoscale_setting` for App Service Plan |
| Medium | No CMK | Document CMK path in README; add optional `azurerm_key_vault_key` block |
| Low | No AZ config | Add `zone_redundant = true` on App Service Plan (Premium SKU required) |


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | ~72% | Initial assessment. No IaC changes — gaps documented in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
