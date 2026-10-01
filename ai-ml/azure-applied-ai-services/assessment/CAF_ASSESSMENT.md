# CAF Assessment — Azure Applied AI Services

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/azure-applied-ai-services/`
**Source:** https://learn.microsoft.com/en-us/azure/applied-ai-services/
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 4/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 18/29 checks passed (~62%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on both Cognitive accounts (Language + ComputerVision)
- Diagnostic settings on both services routing to Log Analytics
- Log Analytics workspace always deployed

### ❌ Gaps
- No VNet, NSG, or private endpoints — public network access not disabled
- No availability zone or multi-region deployment
- No Key Vault for credential or API key management

---

## Security

### ✅ Compliant
- System-assigned managed identities on both Cognitive accounts
- Diagnostic settings (allLogs + AllMetrics) on both accounts to Log Analytics
- Custom subdomain names configured for tenant isolation
- All 6 mandatory CAF tags present

### ❌ Gaps
- Public network access not explicitly disabled on either account
- No VNet, NSG, or private endpoints configured
- No Key Vault for API credential orchestration
- No RBAC role assignment to downstream consumer identities

---

## Cost Optimization

### ✅ Compliant
- Standard SKU (no over-provisioned tier)
- Log Analytics on PerGB2018
- No unnecessary supporting resources

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No API call quota or usage alerts

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on both Language and ComputerVision accounts
- Log Analytics workspace always deployed
- All 6 CAF tags consistently applied
- Custom subdomains improve manageability and FQDN routing

### ❌ Gaps
- No monitor metric alert or action group for service errors or throttling

---

## Performance Efficiency

### ✅ Compliant
- Separate accounts for Language and ComputerVision (workload isolation — no noisy neighbour)
- Standard SKU supports full API call throughput
- Custom subdomain enables multi-endpoint routing patterns

### ❌ Gaps
- No throughput or latency monitoring alerts
- No CDN or API Management gateway in front for rate limiting and caching
- No storage account for payload staging

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No network isolation | Add `azurerm_virtual_network`, `azurerm_subnet`, and `azurerm_private_endpoint` for both accounts; set `public_network_access_enabled = false` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No Key Vault | Add `azurerm_key_vault` for API key rotation management |
| Medium | No alerting | Add `azurerm_monitor_metric_alert` for both services (error rate, throttling) |
| Low | No RBAC assignments | Add explicit `azurerm_role_assignment` for Cognitive Services User to downstream consumer identities |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~62% | Initial assessment. Diagnostic coverage is strong; network isolation and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
