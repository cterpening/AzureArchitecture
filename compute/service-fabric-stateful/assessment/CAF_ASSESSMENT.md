# CAF Assessment — Service Fabric Stateful

**Last assessed:** 2026-10-02
**Pattern:** `compute/service-fabric-stateful/`
**Source:** https://learn.microsoft.com/en-us/azure/service-fabric/service-fabric-reliable-services-introduction
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/7 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 20/31 checks passed (~65%)

---

## Reliability

### ✅ Compliant
- Automated Key Vault self-signed certificate generation with auto-renewal policy
- `ClusterProtectionLevel = "EncryptAndSign"` — node-to-node encryption enforced
- Silver reliability tier (5 nodes minimum SLA)
- Storage diagnostics sink for SF diagnostic events
- User-assigned managed identity

### ❌ Gaps
- Storage diagnostics use protected storage account keys (not managed identity)
- No autoscale on node type
- No private endpoints

---

## Security

### ✅ Compliant
- `ClusterProtectionLevel = "EncryptAndSign"` — strongest protection level
- Automated certificate management via Key Vault (auto-renewal policy)
- User-assigned managed identity
- Log Analytics diagnostic settings
- All 6 mandatory CAF tags present

### ❌ Gaps
- Storage diagnostics connection uses protected storage account keys
- No private link for cluster endpoint (management API publicly accessible)
- No NSG on cluster subnet
- UAI RBAC role assignments absent (Contributor or resource-specific roles)

---

## Cost Optimization

### ✅ Compliant
- Silver reliability tier (5 nodes — minimum for production SLA)
- Storage Standard LRS for diagnostic data
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No secondary node type for burst workloads (all workloads on primary node type)

---

## Operational Excellence

### ✅ Compliant
- Certificate auto-renewal via Key Vault policy (reduces operational toil)
- Both Log Analytics and storage diagnostics sinks (comprehensive event coverage)
- User-assigned managed identity
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for cluster health degradation

---

## Performance Efficiency

### ✅ Compliant
- Silver reliability tier provides adequate performance for stateful services
- Configurable VM SKU for node type
- `ClusterProtectionLevel = "EncryptAndSign"` with acceptable performance overhead

### ❌ Gaps
- No autoscale on node type
- No secondary node type for read/write workload separation
- Underlying VMSS configuration not directly optimized (managed by SF)

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Storage key auth | Add managed identity to storage account access; change diagnostics storage to use managed identity instead of protected account keys |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No private link | Add private endpoint for SF cluster management endpoint |
| Medium | No NSG | Add NSG for cluster subnet with SF required ports |
| Low | UAI RBAC absent | Add `azurerm_role_assignment` for UAI to required resources |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~65% | Initial assessment. Certificate management and EncryptAndSign are standout strengths; storage auth and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The automated Key Vault certificate generation with auto-renewal is one of the most operationally mature configurations in the compute group — a reference implementation for certificate lifecycle management.
- `ClusterProtectionLevel = "EncryptAndSign"` is the only acceptable production setting — it correctly enforces both node encryption and signature verification.
