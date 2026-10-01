# CAF Assessment — Arc-Enabled SQL

**Last assessed:** 2026-10-02
**Pattern:** `hybrid/arc-enabled-sql/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-arc/data/managed-instance-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/6 | ✅ 5/6 |
| Security | ⚠️ Partial 3/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 2/4 | ✅ 4/4 |
| Operational Excellence | ⚠️ Partial 3/5 | ✅ 5/5 |
| Performance Efficiency | ✅ 3/4 | ✅ 4/4 |

**Sandbox score:** ~52% — good security posture on KV/storage; broken diagnostic reference and KV purge protection gap undermine it
**Production score (hardening applied):** ~84% — strong compliance after diagnostic fix, purge protection, and private endpoints

---

## Reliability

### ✅ Compliant
- Key Vault provisioned — secrets management foundation for Arc SQL operations
- `SystemAssigned` MI on storage — secure storage access
- 90-day Log Analytics workspace retention — adequate audit history for SQL compliance
- Policy and Defender ARM templates — security baseline governance

### ❌ Gaps
- **Critical:** Diagnostic setting targets `azurerm_arc_machine.main` which is not declared in this pattern — **will fail `terraform plan`**. **Fix broken diagnostic reference to an existing resource.**
- `KV purge_protection=false` — Key Vault data (including Arc SQL credentials) can be permanently deleted without recovery. **Set `purge_protection_enabled=true`.**

---

## Security

### ✅ Compliant
- `DataClassification=Confidential` tag — appropriate for Arc SQL data
- `SystemAssigned` MI on storage — no stored credentials for storage operations
- Key Vault provisioned — secrets management infrastructure present
- Policy + Defender ARM templates — governance and threat detection baseline

### ❌ Gaps
- **Critical:** Broken diagnostic reference (`azurerm_arc_machine.main`) — security logging misconfigured. **Fix diagnostic target to declared resource.**
- `KV purge_protection=false` — accidental/malicious KV deletion is unrecoverable. **Set `purge_protection_enabled=true`.**
- No private endpoint for KV or storage — secrets and data traffic over public internet. **Add `azurerm_private_endpoint` for both KV and storage.**
- Defender API uses old preview API version — may not surface all Defender for SQL capabilities. **Update to current stable API version.**

---

## Cost Optimization

### ✅ Compliant
- `SystemAssigned` MI — no extra identity object costs
- 90-day LAW retention — proportionate for SQL compliance requirements
- ARM templates for Policy/Defender — reuses existing governance infrastructure

### ❌ Gaps
- No budget alert — Arc SQL MI is vCore-licensed; costs scale with core count. **Add `azurerm_consumption_budget_resource_group`.**
- Defender for SQL pricing adds per-server cost — document and alert on this. **Include Defender cost in budget alert threshold.**

---

## Operational Excellence

### ✅ Compliant
- `DataClassification=Confidential` — correct classification for financial/sensitive SQL data
- Key Vault provisioned — operational secrets management
- Policy + Defender ARM templates — operational governance and threat detection
- 90-day LAW retention — operational audit history

### ❌ Gaps
- **Critical:** Broken diagnostic reference — operational logging non-functional. **Fix `azurerm_arc_machine.main` → existing declared resource.**
- `KV purge_protection=false` — operational risk of unrecoverable KV deletion. **Enable purge protection.**
- No output exposing Key Vault URI for downstream consumer use. **Add KV URI to `outputs.tf`.**

---

## Performance Efficiency

### ✅ Compliant
- `SystemAssigned` MI — low-latency credential resolution for storage
- 90-day LAW retention — query performance tuned via retention management
- ARM template approach — correct pattern for unsupported provider resources

### ❌ Gaps
- No storage tier guidance for Arc SQL data files. **Document recommended storage tier (Premium SSD or Ultra Disk) for Arc SQL MI workloads.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken diagnostic reference | Fix `azurerm_arc_machine.main` to reference an existing declared resource | [ ] |
| High | KV purge protection disabled | Set `purge_protection_enabled=true` on Key Vault | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No private endpoints | Add `azurerm_private_endpoint` for Key Vault and storage account | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~52% / ~84% | Initial full 5-pillar assessment. Broken diagnostic reference, KV purge protection, and private endpoint gaps identified. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `azurerm_arc_machine.main` reference in the diagnostic setting refers to a resource that does not exist in this pattern — it is likely a copy-paste from an Arc machine pattern. The diagnostic setting should target the Arc SQL MI resource or the storage account, depending on what operational telemetry is needed.
- Arc SQL MI is licensed per vCore under the Azure Hybrid Benefit model — the license type (`BasePrice` vs `LicenseIncluded`) has a significant cost difference and should be parameterised.
- KV purge protection with a 7-day (minimum) or 90-day retention period is required for FIPS 140-2 compliance scenarios — enable it regardless of environment tier.
