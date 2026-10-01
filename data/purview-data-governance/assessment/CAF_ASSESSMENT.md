# CAF Assessment — Purview Data Governance

**Last assessed:** 2026-10-02
**Pattern:** `data/purview-data-governance/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 |
| Security | ❌ Gaps | 1/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 11/23 checks passed (~62%)

---

## Reliability

### ✅ Compliant
- Purview MSI automatically assigned `Storage Blob Data Reader` RBAC on storage
- Event Hub provisioned for governance scan status notifications
- Diagnostic settings with `ScanStatusLogEvent` forwarded to Log Analytics

### ❌ Gaps
- No private endpoints — Purview scan traffic crosses public internet
- Event Hub not linked to Purview account in Terraform — notification delivery not wired

---

## Security

### ✅ Compliant
- Purview MSI with `Storage Blob Data Reader` RBAC (least-privilege scan access)

### ❌ Gaps
- No `azurerm_private_endpoint` for Purview account (portal, catalog, scan sub-resources)
- No `azurerm_private_endpoint` for storage or Event Hubs
- Public network access not restricted on Purview account
- Event Hub not linked to Purview in Terraform — scan notifications unprotected

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No scan scheduling to avoid continuous background capacity consumption
- No data map capacity unit right-sizing guidance

---

## Operational Excellence

### ✅ Compliant
- Automated RBAC: Purview MSI → `Storage Blob Data Reader` (declarative)
- Event Hub provides async scan status notification pipeline
- Diagnostic settings with `ScanStatusLogEvent` for scan observability
- CAF-consistent tags applied

### ❌ Gaps
- Event Hub endpoint not linked to Purview in Terraform — wiring incomplete

---

## Performance Efficiency

### ✅ Compliant
- Purview MSI with `Storage Blob Data Reader` enables optimized scan throughput
- Event Hub provides high-throughput, low-latency scan notification delivery
- Diagnostic settings enable scan performance monitoring

### ❌ Gaps
- No private endpoints — scan network path not optimized
- No managed VNet for scan integration runtime

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | Event Hub not linked to Purview | Add `azurerm_purview_account_event_hub_endpoint` wiring Event Hub to Purview account |
| Medium | No private endpoints | Add `azurerm_private_endpoint` for Purview (portal + catalog), ADLS Gen2, and Event Hubs |
| Medium | Public access enabled | Set `public_network_access_enabled = false` on `azurerm_purview_account` |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~62% | Initial assessment. |
