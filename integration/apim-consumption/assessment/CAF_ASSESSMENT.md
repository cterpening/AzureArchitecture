# CAF Assessment — APIM Consumption

**Last assessed:** 2026-10-02
**Pattern:** `integration/apim-consumption/`
**Source:** https://learn.microsoft.com/en-us/azure/api-management/api-management-key-concepts

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/7 | ⚠️ Partial 4/7 |
| Security | ⚠️ Partial 4/9 | ✅ 7/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 3/7 | ✅ 6/7 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 5/5 |

**Sandbox score:** ~50% — lightweight serverless APIM pattern, lacking in-pattern monitoring and secret management
**Production score (hardening applied):** ~75% — improved with embedded LAW, App Insights, and Key Vault

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.log_analytics_workspace_id` | `""` | Target LAW ID for diagnostic settings | Optional external workspace reference |

---

## Reliability

### ✅ Compliant
- API Management Consumption SKU features built-in serverless autoscaling and high availability
- API-level rate limiting policy prevents backend overload (100 calls per 60s)

### ❌ Gaps
- Consumption tier does not support Azure Availability Zones or multi-region deployment.
- No SLA guarantees for dedicated compute resources; subject to cold starts.
- Dependent on external backend availability with no circuit breaker policy configured.

---

## Security

### ✅ Compliant
- Rate-limit policy configured at the API level (100 calls/60 seconds) to mitigate DDoS/abuse
- CAF tags defined in `locals.tf` including `DataClassification = "Internal"`
- HTTPS enforced for all incoming API traffic

### ❌ Gaps
- Diagnostic setting is conditional on an external LAW ID; no LAW is provisioned inside the pattern.
- No Key Vault for storing named values, backend secrets, or API keys.
- No managed identity configured on the APIM Consumption instance for backend authentication.

---

## Cost Optimization

### ✅ Compliant
- Consumption SKU incurs no hourly base cost — pure pay-per-execution model
- Ideal for lightweight, serverless, or spiky workloads

### ❌ Gaps
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**
- High call volumes can become more expensive than dedicated Standard/Premium tiers over time.

---

## Operational Excellence

### ✅ Compliant
- Standard CAF tagging applied via locals
- Terraform structure is concise and clearly organized

### ❌ Gaps
- Diagnostic settings are conditional and inactive if no workspace ID is passed.
- No Application Insights integration or `azurerm_api_management_logger` configured for tracing.
- No alert rules configured for API gateway 4xx/5xx error spikes or latency.

---

## Performance Efficiency

### ✅ Compliant
- Built-in instant auto-scaling to meet traffic spikes up to Consumption limits
- Rate limiting protects upstream/downstream services from saturation

### ❌ Gaps
- Cold start latency inherent to serverless Consumption tier.
- No APIM distributed caching configured.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Missing dedicated monitoring | Add `azurerm_log_analytics_workspace` + `azurerm_application_insights` inside the pattern; make diagnostics unconditional | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing App Insights tracing | Add `azurerm_api_management_logger` for Application Insights request tracing | [ ] |
| Low | Backend secrets exposed | Add Key Vault named value for backend API key management | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~50% / ~75% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
