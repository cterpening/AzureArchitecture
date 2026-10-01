# CAF Assessment — Storage Lifecycle Management

**Last assessed:** 2026-10-02
**Pattern:** `storage/storage-lifecycle-mgmt/`
**Source:** https://learn.microsoft.com/en-us/azure/storage/blobs/lifecycle-management-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/6 |
| Operational Excellence | ⚠️ Partial | 2/5 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 12/29 checks passed (~41%)

---

## Reliability

### ✅ Compliant
- User-assigned managed identity created
- Diagnostic settings wired to storage account (via reference)

### ❌ Gaps
- `main.tf` is a skeleton — storage account and lifecycle policy resources are absent from `main.tf` (expected in other `.tf` files)
- No VNet or private endpoint visible in `main.tf`
- No availability zone or redundancy configuration visible

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- All 6 mandatory CAF tags applied (via locals)
- Diagnostic settings configured for storage account

### ❌ Gaps
- Storage account and lifecycle policy not in `main.tf` — cannot assess full security posture
- No network_rules configuration visible
- No Key Vault for CMK encryption
- No private endpoint visible

---

## Cost Optimization

### ✅ Compliant
- Pattern concept is specifically about cost optimization (Hot → Cool → Archive tiering)
- Log Analytics on PerGB2018
- `required_version >= 1.3.0` (current Terraform best practice)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- Lifecycle policy not visible in `main.tf` — cost optimization rules may not be implemented
- No lifecycle rule specifics (transition days, archive policy) to assess

---

## Operational Excellence

### ✅ Compliant
- UAI and diagnostic wiring present in `main.tf`

### ❌ Gaps
- Pattern's core feature (lifecycle management policy) not in `main.tf`
- No monitor alert for storage capacity thresholds or lifecycle policy execution errors

---

## Performance Efficiency

### ✅ Compliant
- Lifecycle management enables automatic data tiering (Hot → Cool → Archive) for storage performance economics

### ❌ Gaps
- Lifecycle policy not visible — tiering configuration unknown
- No throughput monitoring
- No last-access time tracking for intelligent tiering decisions

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Skeleton main.tf | Add `azurerm_storage_account` with TLS 1.2, deny network rules, and system identity directly to `main.tf` or verify which `.tf` file contains it |
| High | No lifecycle policy visible | Confirm `azurerm_storage_management_policy` exists in pattern; if not, add rules: Hot→Cool (30 days), Cool→Archive (90 days), delete (365 days) |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No network isolation | Add `network_rules { default_action = "Deny" }` with AzureServices bypass + private endpoint |
| Low | No last-access tracking | Enable last-access time tracking on storage account for intelligent tiering |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~41% | Initial assessment. main.tf is a skeleton — lifecycle management policy (the pattern's purpose) not confirmed present. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Assessment is limited by `main.tf` being a skeleton — other `.tf` files in the pattern should be reviewed to confirm the storage account and lifecycle policy exist.
- The pattern concept is sound — lifecycle management is directly aligned with the Cost Optimization CAF pillar. The implementation just needs to be verified and completed.
- If the lifecycle policy does not exist in any `.tf` file, adding it is the single highest-value change for this pattern.
