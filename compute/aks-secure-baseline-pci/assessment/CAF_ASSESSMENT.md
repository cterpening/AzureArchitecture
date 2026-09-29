# CAF Assessment — AKS Secure Baseline for PCI-DSS

**Last assessed:** 2026-09-29
**Pattern:** `compute/aks-secure-baseline-pci/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-pci/aks-pci-intro
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 5/8 |
| Security | ✅ Compliant | 8/8 |
| Cost Optimization | ⚠️ Partial | 3/7 |
| Operational Excellence | ✅ Compliant | 7/7 |
| Performance Efficiency | ⚠️ Partial | 4/6 |

**Overall:** ⚠️ Partial — 27/36 checks passed (~75%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity
- RBAC fully configured
- Diagnostic settings comprehensive
- Key Vault for secret management
- Multiple node pools (system + cardholder data environment)

### ❌ Gaps
- No availability zones on node pools
- No cluster autoscaler
- No pod disruption budgets in IaC
- No multi-region DR path (PCI requires RTO/RPO documentation)

---

## Security

### ✅ Compliant
- System-assigned managed identity on all components
- RBAC on cluster and all resources
- Key Vault CSI driver
- Azure Policy add-on for PCI compliance policies
- Diagnostic settings on all resources
- All 6 mandatory CAF tags with defaults including `DataClassification`
- Network policies enforced
- Container Registry with private access
- Audit logging enabled (PCI DSS 10.x)

---

## Cost Optimization

### ✅ Compliant
- Variable-driven SKUs
- Log Analytics retention configurable

### ❌ Gaps
- No budget alert (PCI environments still need cost governance)
- No spot instances (appropriate — PCI workloads need stability)
- High baseline cost not documented (PCI Premium SKUs add significant cost)

---

## Operational Excellence

### ✅ Compliant
- Comprehensive diagnostics across all resources
- Log Analytics workspace
- Azure Policy compliance reporting
- Container Insights
- All 6 CAF tags
- README and ARCHITECTURE.md with compliance notes

---

## Performance Efficiency

### ✅ Compliant
- Dedicated CDE node pool
- Azure CNI networking
- Premium ACR for geo-replication capability
- Node pool VM sizes configurable

### ❌ Gaps
- No autoscale (tradeoff: PCI requires change control, autoscale adds complexity)
- No load testing configuration
- No network performance baseline documented

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No AZ on node pools | Add `zones = ["1","2","3"]` — required for PCI HA |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with PCI env tagging |
| Medium | No autoscaler | Add autoscaler with change-control guidance in README |
| Medium | RTO/RPO not documented | Add DR section to ARCHITECTURE.md with RPO/RTO targets |
| Low | Cost documentation | Add cost estimate section to README for PCI SKU requirements |


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | ~75% | Initial assessment. No IaC changes — gaps documented in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
