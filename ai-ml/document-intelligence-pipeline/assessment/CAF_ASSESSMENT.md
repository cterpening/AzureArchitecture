# CAF Assessment — Document Intelligence Pipeline

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/document-intelligence-pipeline/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 5/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 23/33 checks passed (~70%)

---

## Reliability

### ✅ Compliant
- Complete multi-service pipeline (Document Intelligence, AI Search, OpenAI GPT-4o, Key Vault, Storage)
- System-assigned managed identities on all services with precise RBAC roles
- Key Vault with RBAC authorization and purge protection
- Log Analytics workspace always deployed

### ❌ Gaps
- No VNet or private endpoints — all services publicly accessible
- OpenAI network ACL defaults to Allow (no deny rule)
- No availability zone configuration

---

## Security

### ✅ Compliant
- System-assigned managed identities across all services (no shared keys in pipelines)
- Precise RBAC assignments (Storage Blob Data Contributor, Search Index Data Contributor, Cognitive Services User, Key Vault Secrets Officer)
- Key Vault with RBAC authorization and purge protection
- Storage containers set to private access
- Comprehensive diagnostic settings on Search, Document Intelligence, and OpenAI
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet, NSG, or private endpoints — pipeline services publicly reachable
- OpenAI network ACL not set to Deny (`network_acls` block absent)
- Storage account public network access not explicitly disabled

---

## Cost Optimization

### ✅ Compliant
- Standard SKU on all services (no over-provisioned tiers)
- OpenAI GPT-4o capacity variable-driven
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — GPT-4o + Search combination can incur significant costs
- No OpenAI token quota alert

---

## Operational Excellence

### ✅ Compliant
- Comprehensive diagnostic settings on Search, Document Intelligence, and OpenAI
- Log Analytics workspace always deployed
- All 6 CAF tags present and consistently applied
- RBAC role assignments explicitly defined in code
- Key Vault RBAC authorization mode

### ❌ Gaps
- No monitor alert rules (diagnostics captured but no proactive alerting)

---

## Performance Efficiency

### ✅ Compliant
- Complete end-to-end pipeline reduces inter-service latency
- Search Standard SKU supports semantic ranking for document retrieval
- OpenAI GPT-4o model capacity variable-driven
- Storage containers pre-provisioned for pipeline stages

### ❌ Gaps
- No APIM gateway for OpenAI token rate limiting and request caching
- No autoscale on AI Search replicas for high-volume indexing

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — critical for GPT-4o usage at scale |
| High | No network isolation | Add VNet, subnets, private endpoints for Document Intelligence, OpenAI, Search, and Storage; set `network_acls { default_action = "Deny" }` on OpenAI |
| Medium | Storage public access | Set `network_rules { default_action = "Deny" }` on storage account |
| Medium | No alerting | Add `azurerm_monitor_metric_alert` for OpenAI throttling and Search query latency |
| Low | No APIM | Add `azurerm_api_management` for OpenAI token rate limiting |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~70% | Initial assessment. Most complete AI pipeline pattern in repo; network isolation and budget alert are the primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is one of the strongest patterns in the AI/ML group — the RBAC structure and comprehensive diagnostic coverage are excellent models for other patterns.
- The combination of GPT-4o + AI Search at scale can incur significant costs — budget alerts are critical.
- Network isolation would significantly improve the security posture of this end-to-end pipeline.
