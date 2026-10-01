# CAF Assessment — Azure Elastic SAN

**Last assessed:** 2026-10-02
**Pattern:** `storage/azure-elastic-san/`
**Source:** https://learn.microsoft.com/en-us/azure/storage/elastic-san/elastic-san-introduction
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 3/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 15/29 checks passed (~52%)

---

## Reliability

### ✅ Compliant
- Premium_LRS SKU for low-latency, high-throughput workloads
- Encryption at rest enabled at volume group level
- Log Analytics workspace deployed

### ❌ Gaps
- Diagnostic settings reference `azurerm_elastic_san.main` but resource is declared as `.this` — **deployment blocker**
- No private endpoint or `virtual_network_rule` on volume group — SAN volumes accessible without VNet restriction
- User-assigned identity created but not wired to Elastic SAN resource

---

## Security

### ✅ Compliant
- Encryption at rest enabled on volume group
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings — deployment blocker
- UAI not attached to Elastic SAN resource (`identity` block missing)
- No virtual_network_rule on volume group (no iSCSI client restriction)
- Volume group uses platform-managed key only — no CMK
- No private endpoint on volume group

---

## Cost Optimization

### ✅ Compliant
- Premium_LRS provisioned at minimum viable size (1 TiB base)
- Volume sized at 256 GiB (right-sized for demo)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No capacity utilization monitoring (Elastic SAN billed on provisioned capacity)

---

## Operational Excellence

### ✅ Compliant
- Volume group and volume defined as code
- All 6 CAF tags present

### ❌ Gaps
- Resource reference mismatch — highest-priority fix
- UAI created but not attached to resource
- No monitor alert for SAN IOPS or throughput saturation

---

## Performance Efficiency

### ✅ Compliant
- Premium_LRS provides consistent sub-millisecond latency for iSCSI workloads
- Separate volume for data isolation

### ❌ Gaps
- No throughput or IOPS monitoring configured
- Volume group has no VNet restriction — all iSCSI clients on the internet could theoretically connect
- No performance tier documentation (base vs additional capacity units)

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | Change `azurerm_elastic_san.main` → `azurerm_elastic_san.this` in `azurerm_monitor_diagnostic_setting` |
| High | UAI not wired | Add `identity { type = "UserAssigned"; identity_ids = [azurerm_user_assigned_identity.this.id] }` to Elastic SAN resource block |
| High | No VNet restriction | Add `virtual_network_rule` to volume group block with allowed subnet IDs |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No CMK | Add `azurerm_key_vault_key` + `disk_encryption_set` for customer-managed encryption |
| Low | No private endpoint | Add `azurerm_private_endpoint` for Elastic SAN volume group |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~52% | Initial assessment. Resource ref bug and UAI attachment are blockers; VNet restriction is primary security gap. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Elastic SAN is a relatively new service — the Terraform provider support is still maturing. Some properties (CMK, private endpoint) may require specific API versions.
- The UAI is declared but unattached — this is a copy-paste pattern issue common across the storage group.
- VNet rules on the volume group are essential; without them, any iSCSI initiator with network access can attempt to connect to the SAN.
