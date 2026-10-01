# CAF Assessment — CycleCloud HPC

**Last assessed:** 2026-10-02
**Pattern:** `hpc/cyclecloud-hpc/`
**Source:** https://learn.microsoft.com/en-us/azure/cyclecloud/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ✅ 4/5 | ✅ 5/5 |
| Security | ⚠️ Partial 4/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 5/5 |
| Operational Excellence | ✅ 5/6 | ✅ 6/6 |
| Performance Efficiency | ✅ 4/5 | ✅ 5/5 |

**Sandbox score:** ~63% — strong baseline with SSH hardening and storage TLS, but overly broad IAM role
**Production score (hardening applied):** ~86% — strong compliance after role scoping + NSG + budget alert

---

## Reliability

### ✅ Compliant
- Storage diagnostics to LAW — comprehensive storage-layer observability
- Full outputs + variable validations — safe operator experience, catches misconfiguration early
- `merge()` tag pattern with `var.tags` override — consistent tagging across all resources
- Storage account TLS 1.2 enforced — encrypted data access

### ❌ Gaps
- No NSG on subnets — CycleCloud and HPC subnets have no network-layer protection. Loss of a compromised node could propagate laterally. **Add `azurerm_network_security_group` for both subnets.**

---

## Security

### ✅ Compliant
- SSH-only authentication (`disable_password_authentication=true`) — no password brute-force risk
- TLS 1.2 minimum on storage — encrypted data at rest access
- No public blob access on storage (`allow_nested_items_to_be_public=false`) — data exposure prevented
- `merge()` tag pattern enables DataClassification inheritance
- Storage diagnostics — data access audit trail

### ❌ Gaps
- Contributor role scoped to entire resource group for CycleCloud VM — overly broad. **Scope CycleCloud MI role to specific resources (storage + VNet + compute) instead of RG-level Contributor.**
- No NSG on subnets — all inbound/outbound traffic unrestricted at subnet level. **Add NSG for CycleCloud management and HPC compute subnets.**
- No private endpoint for storage — HPC job data traverses public internet. **Add `azurerm_private_endpoint` for storage account.**

---

## Cost Optimization

### ✅ Compliant
- Variable validations prevent accidental oversized VM deployment
- Storage TLS 1.2 — no cost overhead from weaker encryption fallback
- Full outputs — enables downstream cost reporting automation

### ❌ Gaps
- No budget alert — HPC workloads can burst unexpectedly and generate large bills within hours. **Add `azurerm_consumption_budget_resource_group` with a low alert threshold.**
- No spot/low-priority compute node guidance. **Document CycleCloud spot node configuration for cost-optimised batch jobs in ARCHITECTURE.md.**

---

## Operational Excellence

### ✅ Compliant
- Full outputs + variable validations — safe operator experience
- `merge()` tag pattern — consistent tagging reduces inventory management effort
- Storage diagnostics to LAW — storage operational events captured
- SSH-only auth — simplified credential management

### ❌ Gaps
- No NSG — network operations lack visibility (no NSG flow logs available without NSG). **Add NSG + enable NSG flow logs for operational network visibility.**

---

## Performance Efficiency

### ✅ Compliant
- CycleCloud VM manages burst compute — scales to meet HPC job demand
- TLS 1.2 on storage — minimal performance overhead vs older TLS
- Variable validations — prevent undersized or oversized VM selection at deploy time
- Storage account for HPC data — high-throughput storage tier available

### ❌ Gaps
- No private endpoint for storage — HPC data transfer over public internet introduces latency and bandwidth constraints. **Add private endpoint for sub-millisecond storage access from HPC nodes.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | CycleCloud MI role too broad | Scope role assignment from RG-level Contributor to specific resources (storage, VNet, compute) | [ ] |
| High | No NSG on subnets | Add `azurerm_network_security_group` for CycleCloud management and HPC compute subnets | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with low alert threshold for HPC burst cost | [ ] |
| Medium | No private endpoint for storage | Add `azurerm_private_endpoint` for storage account | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% / ~86% | Initial full 5-pillar assessment. Overly broad IAM role, missing NSGs, and HPC budget alert gaps identified. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The RG-level Contributor role for CycleCloud is the most critical security gap — CycleCloud only needs rights to create/delete compute VMs, read VNet configuration, and read/write the storage account. Narrowing this role significantly reduces blast radius if the CycleCloud VM is compromised.
- Budget alerts for HPC are particularly important because CycleCloud can scale to hundreds of VMs in minutes — a misconfigured job can exhaust a monthly budget in a few hours without a budget alert.
- NSG flow logs require an NSG to exist — adding NSGs is a prerequisite for network visibility as well as security hardening.
