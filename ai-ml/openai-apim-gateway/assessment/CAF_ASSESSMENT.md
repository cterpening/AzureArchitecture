# CAF Assessment — OpenAI APIM Gateway

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/openai-apim-gateway/`
**Source:** https://learn.microsoft.com/en-us/azure/api-management/api-management-howto-integrate-openai
**Origin:** azure-architecture-center

**December 2026 implementation update.** The scoring below is historical. Both implementations now require an APIM subscription on the chat route, default to optional metadata-only monitoring, and provide saved searches by subscription and model. The backend still uses a Key Vault named value. [Current behavior and adoption](../README.md)

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 5/8 |
| Cost Optimization | ⚠️ Partial | 3/6 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 23/34 checks passed (~68%)

---

## Reliability

### ✅ Compliant
- APIM system-assigned managed identity with Key Vault Secrets User RBAC
- Key Vault with purge protection and RBAC authorization
- Dual diagnostic settings (APIM Gateway logs + OpenAI Audit logs) to Log Analytics
- Log Analytics workspace always deployed

### ❌ Gaps
- No VNet integration for APIM or private endpoints for Key Vault and OpenAI
- APIM in Developer SKU (no SLA, no HA)
- No availability zone configuration

---

## Security

### ✅ Compliant
- APIM system-assigned managed identity with Key Vault Secrets User RBAC
- Key Vault with purge protection and RBAC authorization
- Token rate limiting policy (`azure-openai-token-limit`) in APIM inbound processing
- Key Vault secret used for OpenAI API key (not plain variable)
- Dual diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- APIM stores primary access key in Key Vault — should use managed identity token auth to OpenAI backend instead of API key
- No VNet integration on APIM or private endpoints for Key Vault and OpenAI
- OpenAI network ACL default action is Allow (no deny rule)

---

## Cost Optimization

### ✅ Compliant
- Token rate limiting policy prevents runaway token consumption
- OpenAI capacity variable-driven
- Log Analytics on PerGB2018
- APIM Developer SKU for sandbox

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No token quota alert or consumption monitoring on OpenAI deployment
- APIM Developer SKU has no scale-out capability

---

## Operational Excellence

### ✅ Compliant
- Sophisticated APIM inbound policy (token rate limiting, header overrides)
- Dual diagnostic settings (GatewayLogs + OpenAI audit)
- Log Analytics workspace always deployed
- APIM API and policy defined as code (reproducible)
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for APIM 4xx/5xx error rate or OpenAI throttling

---

## Performance Efficiency

### ✅ Compliant
- APIM token rate limiting prevents throttling at the consumer level
- Separate API definition and policy as code (maintainable)
- Application Insights integrated with APIM for latency monitoring

### ❌ Gaps
- No APIM response caching for idempotent requests
- Developer SKU limits concurrent connections and throughput

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | API key auth to OpenAI backend | Replace Key Vault API key with managed identity authentication: add `authentication-managed-identity` APIM policy block targeting OpenAI resource |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | OpenAI network ACL open | Add `network_acls { default_action = "Deny"; ip_rules = [APIM outbound IPs] }` to OpenAI account |
| Medium | No VNet integration | Add APIM VNet integration and private endpoints for Key Vault and OpenAI (requires Standard/Premium APIM SKU) |
| Low | No alerting | Add `azurerm_monitor_metric_alert` for APIM error rate and OpenAI throttling |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~68% | Initial assessment. Token rate limiting policy is standout strength; API key vs managed identity auth is primary security gap. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The token rate limiting APIM policy is the most sophisticated policy implementation in the repo — it is an excellent reference for other APIM patterns.
- Replacing the OpenAI API key auth with managed identity token authentication would eliminate the primary credential management risk.
- For production: upgrade APIM to Standard SKU minimum for VNet integration; Developer SKU has no HA or scale-out.
