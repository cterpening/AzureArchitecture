# CAF Assessment — SAP on Azure

**Last assessed:** 2026-09-29
**Pattern:** `industry/sap-on-azure/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/sap/sap-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 5/8 |
| Security | ✅ Compliant | 7/8 |
| Cost Optimization | ⚠️ Partial | 3/7 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ⚠️ Partial | 4/6 |

**Overall:** ⚠️ Partial — 25/36 checks passed (~69%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on VMs
- RBAC role assignments
- Diagnostic settings on VMs, storage, networking
- NSGs on SAP and database subnets
- Proximity placement groups for latency

### ❌ Gaps
- No availability zone placement on VMs (critical for SAP HA)
- No Azure Site Recovery configuration
- No VM backup policy defined
- No load balancer health probe tuning for SAP (requires specific timers)

---

## Security

### ✅ Compliant
- System-assigned managed identity
- RBAC configured
- Key Vault for credential management
- Diagnostic settings comprehensive
- All 6 mandatory CAF tags with defaults
- NSGs separating SAP app tier from DB tier
- Bastion for admin access (no public IPs on SAP VMs)

### ❌ Gaps
- No disk encryption with customer-managed key (recommended for SAP data)

---

## Cost Optimization

### ✅ Compliant
- VM sizes variable-driven (M-series for HANA recommended but configurable)
- Storage SKU configurable
- Log Analytics retention configurable

### ❌ Gaps
- No budget alert (SAP VMs are among the most expensive in Azure)
- No Reserved Instance guidance (SAP workloads are ideal RI candidates — 3-year saves 50%+)
- No auto-shutdown for non-production SAP systems

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on all resources
- Log Analytics workspace
- SAP-specific monitoring via Azure Monitor for SAP Solutions documented
- All 6 CAF tags present
- README and ARCHITECTURE.md with SAP-specific notes

### ❌ Gaps
- No Azure Monitor for SAP Solutions resource in IaC (optional but recommended)

---

## Performance Efficiency

### ✅ Compliant
- Premium SSD / Ultra Disk for HANA data volumes
- Proximity placement groups for low latency
- Accelerated networking on SAP VMs
- Write Accelerator for HANA log volumes documented

### ❌ Gaps
- No IOPS/throughput baseline documented for right-sizing
- No HANA Large Instance (HLI) path documented

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No AZ placement | Add `zone` argument to VM resources — SAP HA requires zone separation |
| High | No budget alert | Add budget alert — SAP M-series VMs cost $5k-$30k/month |
| High | No VM backup | Add `azurerm_backup_protected_vm` for HANA and app server VMs |
| Medium | No RI guidance | Add cost section to README with RI recommendation |
| Medium | No CMK for disks | Add `disk_encryption_set_id` option for HANA data disks |
| Low | No ASR | Document ASR configuration for DR in ARCHITECTURE.md |


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | ~69% | Initial assessment. No IaC changes — gaps documented in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
