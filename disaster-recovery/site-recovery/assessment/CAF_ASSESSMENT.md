# CAF Assessment — Site Recovery

**Last assessed:** 2026-10-02
**Pattern:** `disaster-recovery/site-recovery/`
**Source:** https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ❌ 1/6 | ⚠️ Partial 4/6 |
| Security | ❌ 1/6 | ⚠️ Partial 4/6 |
| Cost Optimization | ❌ 1/4 | ⚠️ Partial 3/4 |
| Operational Excellence | ❌ 1/5 | ⚠️ Partial 3/5 |
| Performance Efficiency | ❌ 1/4 | ⚠️ Partial 3/4 |

**Sandbox score:** ~28% — near-empty stub; critical ASR resources absent; not deployable
**Production score (hardening applied):** ~68% — viable after full ASR resource implementation

---

## Reliability

### ✅ Compliant
- Log Analytics workspace provisioned — monitoring infrastructure present
- `required_version` set in Terraform — prevents provider drift
- Diagnostic intent present in code — observability pattern acknowledged

### ❌ Gaps
- **Critical:** No `azurerm_recovery_services_vault` — the foundational ASR resource is absent. **Add vault resource immediately.**
- **Critical:** No `azurerm_site_recovery_fabric` (primary + DR) — replication topology undefined. **Add primary and DR fabric resources.**
- **Critical:** No `azurerm_site_recovery_replication_policy` — RPO/RTO policy absent. **Add replication policy with appropriate RPO.**
- `local.resource_group_name` and `local.tags` are undefined — pattern will fail at `terraform plan`. **Define all referenced locals.**

---

## Security

### ✅ Compliant
- Log Analytics workspace provides security event aggregation
- `required_version` pin prevents unvalidated provider upgrades

### ❌ Gaps
- **Critical:** No Recovery Services vault — no managed identity can be assigned. **Add vault + `SystemAssigned` MI.**
- No managed identity on vault — vault operations use no secure credential. **Add `identity { type = "SystemAssigned" }` to vault.**
- `local.resource_group_name` undefined — all resources will fail to deploy, blocking any security configuration. **Fix locals.**
- No private endpoint for vault — replication traffic will be public once vault is added. **Plan private endpoint alongside vault addition.**

---

## Cost Optimization

### ✅ Compliant
- Log Analytics workspace provisioned — reuse reduces cost vs provisioning separately

### ❌ Gaps
- **Critical:** No ASR resources deployed — cost is $0 now but the pattern is non-functional. **Implement full ASR resource chain.**
- No budget alert — ASR costs accumulate per protected VM. **Add `azurerm_consumption_budget_resource_group`.**
- No guidance on ASR cost model (protected instance + data transfer). **Document cost model in ARCHITECTURE.md.**

---

## Operational Excellence

### ✅ Compliant
- Log Analytics workspace — operational monitoring foundation
- `required_version` set — reproducible deployments

### ❌ Gaps
- **Critical:** Near-empty stub — recovery vault, fabrics, replication policy, protection containers all absent. **Implement full ASR chain.**
- `local.resource_group_name` and `local.tags` undefined — will break plan. **Define all locals.**
- No variables or outputs defined. **Add `variables.tf` and `outputs.tf`.**
- No runbook or failover test procedure. **Document in ARCHITECTURE.md.**

---

## Performance Efficiency

### ✅ Compliant
- Log Analytics workspace — foundation for performance monitoring

### ❌ Gaps
- **Critical:** No ASR resources — no replication performance can be assessed. **Implement vault + fabrics + policy.**
- No RPO configuration — replication frequency unknown. **Set replication policy with appropriate RPO (e.g., 30 minutes for critical VMs).**
- No network mapping — failover network assignment unplanned. **Add `azurerm_site_recovery_network_mapping`.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Complete | Recovery vaults | Both native Terraform vaults use system-assigned identities and read the effective backup soft-delete setting. | [x] |
| Critical | No ASR fabrics | Add `azurerm_site_recovery_fabric` for primary and DR regions | [ ] |
| Critical | No replication policy | Add `azurerm_site_recovery_replication_policy` with RPO/RTO settings | [ ] |
| Critical | Undefined locals | Define `local.resource_group_name` and `local.tags` | [ ] |
| High | No managed identity on vault | Add `identity { type = "SystemAssigned" }` to vault | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No protection containers | Add `azurerm_site_recovery_protection_container` + network mapping | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~28% / ~68% | Initial full 5-pillar assessment. Pattern identified as near-empty stub requiring full ASR implementation. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern is a skeleton/stub and is not deployable in its current state. It should be treated as a placeholder requiring full implementation before inclusion in any reference architecture.
- The ASR resource chain order matters: vault → fabric (primary) → fabric (DR) → protection container (primary) → protection container (DR) → container mapping → replication policy. Follow this order in Terraform to avoid dependency errors.
- LAW is already provisioned — wire the vault's diagnostic settings to it as part of the implementation.
