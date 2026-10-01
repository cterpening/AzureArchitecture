# CAF Assessment — Azure Form Recognizer

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/azure-form-recognizer/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 15/28 checks passed (~54%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity enabled
- Diagnostic settings routing allLogs and AllMetrics to Log Analytics
- Log Analytics workspace always deployed

### ❌ Gaps
- No VNet or private endpoint configured — public access unrestricted
- No storage account for document ingestion or training dataset staging
- No availability zone configuration or geo-redundant deployment

---

## Security

### ✅ Compliant
- System-assigned managed identity enabled
- Diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet, NSG, or private endpoint
- Public network access not disabled (`public_network_access_enabled` not set)
- No storage account deployed — document storage security not addressed
- No Key Vault for credential or API key management
- No RBAC role assignments to downstream consumer identities

---

## Cost Optimization

### ✅ Compliant
- Standard S0 SKU (appropriate for sandbox/production)
- Log Analytics on PerGB2018
- Minimal resource footprint

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No API call usage or quota monitoring

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on Form Recognizer account
- Log Analytics workspace always deployed
- All 6 CAF tags consistently applied

### ❌ Gaps
- No monitor alert rules for API errors or throttling

---

## Performance Efficiency

### ✅ Compliant
- Standard S0 SKU supports concurrent API calls and custom model training

### ❌ Gaps
- No storage account for document staging — application integration incomplete
- No throughput or latency alerts
- No CDN or API Management gateway
- No concurrent processing configuration

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No network isolation | Add VNet, subnet, and `azurerm_private_endpoint`; set `public_network_access_enabled = false` |
| High | No storage account | Add `azurerm_storage_account` + containers for raw and processed documents; wire RBAC |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No Key Vault | Add `azurerm_key_vault` for API key management with RBAC authorization |
| Low | No alerting | Add `azurerm_monitor_metric_alert` for error rate and API throttling |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~54% | Initial assessment. Minimal pattern — missing storage, Key Vault, and network isolation for production readiness. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is one of the most minimal patterns in the repo — Form Recognizer without a storage account has limited practical utility.
- Adding a storage account with input/output containers and RBAC would significantly improve both functionality and security posture.
- Note: Azure Form Recognizer has been renamed to Azure AI Document Intelligence; consider updating the pattern slug.
