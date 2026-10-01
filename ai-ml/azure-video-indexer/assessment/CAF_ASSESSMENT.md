# CAF Assessment — Azure Video Indexer

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/azure-video-indexer/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-video-indexer/video-indexer-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 4/6 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 15/29 checks passed (~52%)

---

## Reliability

### ✅ Compliant
- System-assigned identity inside ARM template and separate User-Assigned Managed Identity
- Dynamic tenant ID reference from subscription context in ARM template
- Log Analytics workspace deployed

### ❌ Gaps
- No VNet or private endpoints for Video Indexer account
- No media storage account or Cognitive Services account linked (pipeline incomplete)
- No availability zone or multi-region deployment

---

## Security

### ✅ Compliant
- System-assigned identity in ARM template with dynamic tenant ID
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet, NSG, or private endpoints
- No media storage account deployed (video data has no secure storage)
- No Key Vault for credential management
- Diagnostic setting attached at resource group level via activity log — not directly on Video Indexer resource (limited coverage)
- No RBAC assignments for user-assigned identity

---

## Cost Optimization

### ✅ Compliant
- Standard SKU for Video Indexer (pay-per-use model)
- Log Analytics on PerGB2018
- No over-provisioned resources

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — video indexing can be expensive at scale
- No quota or usage alerts for indexing minutes

---

## Operational Excellence

### ✅ Compliant
- ARM template uses dynamic tenant ID (`data.azurerm_client_config.current.tenant_id`)
- Log Analytics workspace deployed
- All 6 CAF tags present

### ❌ Gaps
- Diagnostic coverage is activity-log only (resource group level) — no Video Indexer resource-level diagnostics
- ARM template deployment creates Terraform state drift risk
- No media storage account or Cognitive Services account linked — pipeline not complete

---

## Performance Efficiency

### ✅ Compliant
- Video Indexer Standard SKU supports parallel video processing

### ❌ Gaps
- No media storage account — video ingestion pipeline not provisioned
- No throughput or processing time monitoring
- No CDN for indexed video delivery
- No Cognitive Services account linked for custom AI enrichment

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No media storage | Add `azurerm_storage_account` for video input/output with private access and TLS 1.2; wire RBAC to managed identity |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | Diagnostic coverage | Add `azurerm_monitor_diagnostic_setting` directly on Video Indexer resource once native Terraform resource is available |
| Medium | No network isolation | Add VNet, subnet, and private endpoint for Video Indexer and Storage |
| Low | No Cognitive Services | Add `azurerm_cognitive_account` link for custom speech/vision AI enrichment |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~52% | Initial assessment. Pattern is incomplete — missing media storage and linked Cognitive Services account. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Video Indexer without a media storage account has very limited practical use — this is the highest-priority gap.
- The ARM template workaround for Video Indexer is a known provider limitation — track as technical debt until `azurerm_video_indexer_account` is GA.
- Video indexing costs are consumption-based and can be significant for long-form content — budget alert is important.
