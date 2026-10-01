# CAF Assessment — AI Content Safety

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/ai-content-safety/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-services/content-safety/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/6 |
| Security | ⚠️ Partial | 5/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 20/29 checks passed (~69%)

---

## Reliability

### ✅ Compliant
- Public network access disabled on Content Safety account (`public_network_access_enabled = false`)
- Private endpoint deployed for Content Safety with DNS zone group
- System-assigned managed identity on both Cognitive accounts
- Log Analytics workspace always deployed

### ❌ Gaps
- OpenAI cognitive account has no private endpoint — only Content Safety is PE-protected; OpenAI remains publicly accessible
- No NSG on the private endpoint subnet — lateral movement risk
- No availability zone or multi-region failover for Content Safety account

---

## Security

### ✅ Compliant
- Private endpoint on Content Safety account with DNS zone group
- Public network access disabled on Content Safety account
- System-assigned managed identities on both accounts
- All 6 mandatory CAF tags present
- Diagnostic settings streaming allLogs and AllMetrics to Log Analytics

### ❌ Gaps
- OpenAI account lacks private endpoint and network ACL — public access open by default
- No NSG attached to private endpoint subnet
- No Key Vault for API key or secret management

---

## Cost Optimization

### ✅ Compliant
- Standard SKU for both Cognitive accounts (no over-provisioned premium tier)
- Log Analytics on PerGB2018 pricing
- GPT-4o capacity configurable via variable

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — Content Safety + OpenAI costs unmonitored
- No token-rate or quota alert on OpenAI deployment

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on both Content Safety and OpenAI accounts
- Log Analytics workspace dedicated to workload
- All 6 CAF tags present and applied consistently
- Private DNS zone properly registered for Content Safety PE

### ❌ Gaps
- No monitor metric alert or action group for anomaly detection (diagnostics captured but no alerting)

---

## Performance Efficiency

### ✅ Compliant
- Separate cognitive accounts for Content Safety and OpenAI (workload isolation)
- GPT-4o model capacity (`gpt_deployment_capacity`) variable-driven
- Private endpoint reduces network latency for Content Safety calls

### ❌ Gaps
- No autoscale or throughput scaling for Content Safety (fixed capacity)
- No CDN or Front Door for global content safety API distribution
- OpenAI deployment capacity hardcoded; no dynamic quota management

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | OpenAI account no PE / open network | Add `azurerm_private_endpoint` for OpenAI account + `azurerm_private_dns_zone_virtual_network_link`; set `network_acls { default_action = "Deny" }` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80%/100% thresholds |
| Medium | No NSG on PE subnet | Add `azurerm_network_security_group` + `azurerm_subnet_network_security_group_association` |
| Medium | No alerting | Add `azurerm_monitor_metric_alert` for Content Safety error rate and OpenAI throttling |
| Low | No Key Vault | Add `azurerm_key_vault` for API key management; use RBAC authorization |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~69% | Initial assessment. Strong Content Safety PE posture; OpenAI network gap identified as primary risk. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The asymmetry between Content Safety (PE-protected) and OpenAI (publicly open) is the most important gap — both should have consistent network posture.
- OpenAI private endpoint requires a separate DNS zone (`privatelink.openai.azure.com`) and VNet link.
