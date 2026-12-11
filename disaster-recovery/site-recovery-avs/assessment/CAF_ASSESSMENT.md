# CAF Assessment — Site Recovery for Azure VMware Solution (AVS)

**Last assessed:** 2026-10-02
**Pattern:** `disaster-recovery/site-recovery-avs/`
**Source:** https://learn.microsoft.com/en-us/azure/site-recovery/avs-tutorial-prepare-azure

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/6 | ✅ 5/6 |
| Security | ⚠️ Partial 3/6 | ✅ 5/6 |
| Cost Optimization | ⚠️ Partial 2/4 | ✅ 4/4 |
| Operational Excellence | ⚠️ Partial 3/5 | ✅ 5/5 |
| Performance Efficiency | ✅ 3/4 | ✅ 4/4 |

**Sandbox score:** ~52% — solid AVS replication chain broken by reference bugs; critical fix required
**Production score (hardening applied):** ~84% — strong compliance after reference fixes + network mapping

---

## Reliability

### ✅ Compliant
- Full ASR fabric + container + mapping chain for VMware/AVS replication — complete replication topology
- `SystemAssigned` MI on vault — secure credential-free vault operations
- Vault soft-delete verification — accidental deletion recovery
- Dual-region resource group structure — primary and DR RGs correctly separated

### ❌ Gaps
- **Critical:** Diagnostic setting and LAW reference `.main` but vault resource is `.this` — **will fail `terraform plan`**. **Fix all `.main` → `.this` references.**
- No network mapping for AVS VNets — failover VMs will have no network connectivity. **Add `azurerm_site_recovery_network_mapping` for AVS VNet topology.**

---

## Security

### ✅ Compliant
- `SystemAssigned` MI on vault — no stored credentials
- Vault soft-delete verification — backup data protected against deletion
- Dual-region RG structure — blast radius contained per region
- ASR fabric chain — replication topology explicitly defined

### ❌ Gaps
- **Critical:** Broken diagnostic reference (`.main`) — security logging non-functional until fixed. **Fix `.main` → `.this`.**
- No private endpoint on vault — ASR replication traffic is public. **Add `azurerm_private_endpoint` for Recovery Services vault.**
- No vault immutability policy — replication data can be overwritten. **Evaluate `immutability_settings` for production.**

---

## Cost Optimization

### ✅ Compliant
- Dual-region RG structure allows cost attribution per region
- `SystemAssigned` MI avoids extra Entra ID object costs

### ❌ Gaps
- No budget alert — AVS + ASR combined costs are substantial. **Add `azurerm_consumption_budget_resource_group` for both primary and DR RGs.**
- No guidance on ASR cost model for VMware workloads (per-instance, data transfer). **Document in ARCHITECTURE.md.**

---

## Operational Excellence

### ✅ Compliant
- Full ASR fabric + container + mapping chain — complete, testable replication topology
- `SystemAssigned` MI — clean operational identity model
- Dual-region RG structure — clear operational boundary between primary and DR
- Vault soft-delete verification — operational safety net for accidental deletion

### ❌ Gaps
- **Critical:** Diagnostic setting reference `.main` — vault operational events not logged. **Fix `.main` → `.this`.**
- No network mapping for AVS VNets — failover will not complete without network assignment. **Add network mapping resource.**

---

## Performance Efficiency

### ✅ Compliant
- Full fabric + container + mapping chain — replication starts immediately after deployment
- Dual-region RGs allow independent performance tuning per region
- `SystemAssigned` MI — low-latency credential resolution

### ❌ Gaps
- No replication policy RPO tuning visible — default RPO may not meet AVS SLA. **Verify replication policy RPO setting matches AVS workload requirements.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken diagnostic + LAW references | Fix all `.main` → `.this` in diagnostic setting and LAW reference | [ ] |
| High | No AVS VNet network mapping | Add `azurerm_site_recovery_network_mapping` for AVS VNet topology | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` for both primary and DR RGs | [ ] |
| Medium | No private endpoint on vault | Add `azurerm_private_endpoint` for Recovery Services vault | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~52% / ~84% | Initial full 5-pillar assessment. Critical broken references and AVS network mapping gap identified. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `.main` → `.this` reference bug is the same pattern seen in `backup-vault` and `backup-vms` — likely shared template origin. All three patterns should be fixed together.
- AVS network mapping is particularly important because AVS uses private VNets that differ from standard Azure VNets — the default network mapping will not work without explicit AVS VNet configuration.
- Private endpoint for Recovery Services vault requires a dedicated subnet in the DR VNet and a private DNS zone (`privatelink.{region}.backup.windowsazure.com`).
