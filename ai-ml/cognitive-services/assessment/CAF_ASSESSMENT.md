# CAF Assessment — Cognitive Services (Multi-Service)

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/cognitive-services/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-services/what-are-ai-services
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ❌ Non-compliant | 2/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 3/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 14/29 checks passed (~48%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity enabled
- Custom subdomain configured for tenant isolation
- Detailed diagnostic log categories configured (Audit, RequestResponse, Trace)

### ❌ Gaps
- `public_network_access_enabled = true` explicitly set — public access intentionally left open
- Diagnostic settings conditional on external variable — monitoring not guaranteed
- No VNet or private endpoint; no availability zone configuration

---

## Security

### ✅ Compliant
- System-assigned managed identity enabled
- Custom subdomain configured

### ❌ Gaps
- `public_network_access_enabled = true` explicitly set — this is the only pattern in the repo that deliberately leaves public access enabled; unacceptable for production
- No VNet, NSG, or private endpoints configured
- Diagnostic settings conditional on externally supplied Log Analytics workspace ID — can be completely absent
- No Key Vault for API key management
- No network ACL deny rule
- No RBAC role assignments to consumer identities

---

## Cost Optimization

### ✅ Compliant
- Standard S0 SKU multi-service (cost-efficient for multi-API workloads)
- No over-provisioned resources

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No API call quota or usage monitoring
- Conditional diagnostics means cost tracking may be absent

---

## Operational Excellence

### ✅ Compliant
- Detailed diagnostic categories (Audit, RequestResponse, Trace) when enabled
- Custom subdomain improves FQDN manageability

### ❌ Gaps
- Conditional diagnostics — monitoring absent unless external workspace ID provided
- No dedicated Log Analytics workspace created — relies on external dependency
- No monitor alert rules

---

## Performance Efficiency

### ✅ Compliant
- Multi-service SKU consolidates multiple AI APIs under one endpoint (reduced call overhead)
- Standard SKU supports full API throughput

### ❌ Gaps
- No throughput or latency alerts
- No API Management gateway for rate limiting and caching
- No private network routing to reduce API call latency

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Public access explicitly enabled | Set `public_network_access_enabled = false`; add VNet + private endpoint |
| High | Conditional diagnostics | Make diagnostics unconditional: always create `azurerm_log_analytics_workspace` and `azurerm_monitor_diagnostic_setting` in the pattern |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No Key Vault | Add `azurerm_key_vault` with RBAC authorization for API key management |
| Low | No RBAC assignments | Add `azurerm_role_assignment` (Cognitive Services User) for downstream consumer identities |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~48% | Initial assessment. This is the only pattern with public access explicitly enabled — highest security risk in AI/ML group. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- **This pattern has the weakest security posture in the AI/ML group** — `public_network_access_enabled = true` is explicitly set, which is unique and intentional but unacceptable for production.
- The conditional diagnostic approach (requires external workspace ID) is a design flaw shared with `ai-ml/ai-search-semantic` — both should be made unconditional.
- Fixing the public access flag and making diagnostics unconditional are the two highest-impact changes for minimal effort.
