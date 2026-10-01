# CAF Assessment — Azure VMware Solution (AVS)

**Last assessed:** 2026-10-02
**Pattern:** `hybrid/azure-vmware-solution/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-vmware/introduction

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 2/6 | ✅ 5/6 |
| Security | ⚠️ Partial 3/6 | ✅ 5/6 |
| Cost Optimization | ⚠️ Partial 2/5 | ✅ 4/5 |
| Operational Excellence | ⚠️ Partial 2/5 | ✅ 5/5 |
| Performance Efficiency | ⚠️ Partial 2/4 | ✅ 4/4 |

**Sandbox score:** ~42% — broken resource references across UAMI, LAW, and diagnostics; will fail plan
**Production score (hardening applied):** ~85% — strong compliance after reference fixes + ExpressRoute + budget alert

---

## Reliability

### ✅ Compliant
- `internet_connection_enabled=false` — correct secure default; AVS private cloud isolated from internet
- Full CAF tags with `DataClassification` — resource attribution and lifecycle management
- Diagnostic settings `allLogs`+`AllMetrics` intent present

### ❌ Gaps
- **Critical:** Multiple `.main` resource reference bugs — UAMI, LAW, and diagnostic setting all reference wrong resource group names. **Fix all `.main` → `.this` reference mismatches.**
- No ExpressRoute circuit provisioned — AVS private cloud has no connectivity to on-premises or Azure VNets without ExpressRoute. **Add `azurerm_express_route_circuit` + connection to AVS private cloud.**
- No redundant ExpressRoute (dual-circuit) for HA. **Evaluate dual ExpressRoute for production AVS.**

---

## Security

### ✅ Compliant
- `internet_connection_enabled=false` — AVS private cloud does not expose VMware workloads to internet
- Full CAF tags with `DataClassification` — data classification enforced at resource level
- Diagnostic `allLogs`+`AllMetrics` intent — security audit logging intended

### ❌ Gaps
- **Critical:** Broken `.main` references on UAMI, LAW, and diagnostic setting — security logging is non-functional. **Fix all references.**
- No private endpoint — management plane traffic over public internet. **Add private endpoint configuration for AVS management.**
- No NSG or Azure Firewall integration for ExpressRoute-connected AVS traffic. **Plan network security for ExpressRoute-connected segments.**

---

## Cost Optimization

### ✅ Compliant
- `internet_connection_enabled=false` — no egress cost for internet-bound VMware traffic
- CAF tags — cost attribution via tags

### ❌ Gaps
- **Critical:** No budget alert — AVS is among the most expensive Azure services (AV36 nodes cost thousands per month). **Add `azurerm_consumption_budget_resource_group` with a high-alert threshold immediately.**
- No guidance on reserved instance pricing for AVS. **Document 1-year or 3-year reserved AVS pricing to reduce costs by up to 40%.**
- No ExpressRoute — cost of not having ExpressRoute is data traversing public internet; plan ExpressRoute costs in budget. **Include ExpressRoute circuit costs in budget alert threshold.**

---

## Operational Excellence

### ✅ Compliant
- `internet_connection_enabled=false` — clean security default reduces operational risk
- Full CAF tag set — operational resource attribution

### ❌ Gaps
- **Critical:** All `.main` reference bugs cause plan failure — pattern is non-deployable. **Fix all broken references before any deployment.**
- No variables or outputs defined. **Add `variables.tf` and `outputs.tf`.**
- No runbook for AVS provisioning (3-4 hour provisioning time). **Document AVS provisioning timeline and post-deployment validation in ARCHITECTURE.md.**

---

## Performance Efficiency

### ✅ Compliant
- `internet_connection_enabled=false` — network traffic bounded to private/ExpressRoute paths
- Diagnostic `allLogs`+`AllMetrics` intent — performance baseline capture planned

### ❌ Gaps
- **Critical:** No ExpressRoute — without it, AVS has no network connectivity and performance cannot be assessed. **Add ExpressRoute circuit.**
- No `azurerm_vmware_private_cloud_express_route_authorization` — ExpressRoute connection authorisation missing even when circuit is added. **Add authorization resource alongside circuit.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Multiple broken `.main` references | Fix UAMI, LAW, and diagnostic setting references from `.main` to correct resource names | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — AVS is extremely expensive | [ ] |
| High | No ExpressRoute circuit | Add `azurerm_express_route_circuit` + connection to AVS private cloud | [ ] |
| Medium | No ExpressRoute authorization | Add `azurerm_vmware_private_cloud_express_route_authorization` alongside circuit | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~42% / ~85% | Initial full 5-pillar assessment. Multiple critical broken references, missing ExpressRoute, and missing budget alert identified. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- AVS provisioning takes 3-4 hours — the Terraform apply will block for this duration. Set appropriate Terraform timeouts and communicate this to operators.
- AVS is billed per AV36/AV36P/AV52 node — a minimum of 3 nodes is required, making this one of the most expensive Azure services. Budget alerts are non-negotiable for AVS deployments.
- The `.main` reference bug pattern is widespread in this pattern — run `grep -r "\.main" *.tf` across all files in this pattern directory and audit every occurrence.
- ExpressRoute for AVS requires both an ExpressRoute circuit (external provider) and an `azurerm_virtual_network_gateway_connection` or AVS-specific ExpressRoute connection resource — plan the full connectivity chain.
