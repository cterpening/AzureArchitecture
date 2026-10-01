# CAF Assessment — CycleCloud Slurm HPC

**Last assessed:** 2026-10-02
**Pattern:** `hpc/cyclecloud-slurm/`
**Source:** https://learn.microsoft.com/en-us/azure/cyclecloud/how-to/configure-slurm

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ❌ 2/6 | ⚠️ Partial 4/6 |
| Security | ❌ 2/7 | ✅ 5/7 |
| Cost Optimization | ⚠️ Partial 2/4 | ✅ 4/4 |
| Operational Excellence | ❌ 1/5 | ⚠️ Partial 4/5 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 5/5 |

**Sandbox score:** ~42% — two critical bugs (hardcoded password + broken references) make this non-deployable and insecure
**Production score (hardening applied):** ~80% — viable after critical fixes and storage hardening

---

## Reliability

### ✅ Compliant
- Premium FileStorage for Slurm shared data — correct for HPC IOPS requirements
- `SystemAssigned` MI on VM — secure credential-free VM operations
- Tag block consistently applied — resource attribution and lifecycle management

### ❌ Gaps
- **Critical:** Diagnostic setting and LAW references `.main` but resources are `.this` — **will fail `terraform plan`**. **Fix all `.main` → `.this` references.**
- **Critical:** `disable_password_authentication=false` with hardcoded admin password — insecure default that will deploy an internet-accessible VM with a known password. **Set `disable_password_authentication=true` and add `admin_ssh_key`.**
- No NSG on subnets — no network protection layer for Slurm control plane or compute nodes.

---

## Security

### ✅ Compliant
- `SystemAssigned` MI on VM — no stored credentials for Azure API operations
- Premium FileStorage — data stored on Azure-managed encrypted storage
- Tag block applied — enables DataClassification tagging

### ❌ Gaps
- **Critical:** `disable_password_authentication=false` + hardcoded admin password — direct security violation. **Set `disable_password_authentication=true` + `admin_ssh_key` block immediately.**
- **Critical:** Broken diagnostic references (`.main`) — security logging non-functional. **Fix `.main` → `.this`.**
- Storage not hardened — no TLS minimum, no `allow_nested_items_to_be_public=false`. **Add `min_tls_version="TLS1_2"` + `allow_nested_items_to_be_public=false` to storage account.**
- No NSG — inbound traffic unrestricted to Slurm head node. **Add NSG restricting SSH to known CIDR ranges.**

---

## Cost Optimization

### ✅ Compliant
- Premium FileStorage correctly sized for HPC IOPS — avoids over-provisioning standard storage
- `SystemAssigned` MI — no extra identity overhead

### ❌ Gaps
- No budget alert — Slurm-managed HPC clusters can burst to large VM fleets. **Add `azurerm_consumption_budget_resource_group` with HPC-appropriate threshold.**
- No spot/low-priority node guidance for Slurm batch jobs. **Document Slurm spot node queue configuration in ARCHITECTURE.md.**

---

## Operational Excellence

### ✅ Compliant
- Premium FileStorage for shared Slurm data — correct architectural choice for multi-node Slurm
- Tag block consistently applied — operational resource attribution

### ❌ Gaps
- **Critical:** Broken diagnostic + LAW references (`.main`) — all operational logging non-functional. **Fix `.main` → `.this`.**
- **Critical:** Hardcoded admin password — operational security risk and compliance violation. **Replace with SSH key authentication.**
- Storage not hardened — missing TLS minimum and public access controls. **Harden storage account configuration.**
- No NSG — network operations have no visibility (no flow logs without NSG). **Add NSG for both Slurm subnets.**

---

## Performance Efficiency

### ✅ Compliant
- Premium FileStorage — high IOPS for Slurm job data (correct for `/scratch` or shared workload data)
- `SystemAssigned` MI — low-latency credential resolution
- HPC-grade VM assumed (parameterised VM size)

### ❌ Gaps
- No private endpoint for Premium FileStorage — NFS mount over public endpoint has higher latency. **Add private endpoint for Premium FileStorage NFS.**
- No InfiniBand/RDMA configuration guidance. **Document InfiniBand-capable VM sizes and cluster placement group configuration in ARCHITECTURE.md.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken diagnostic + LAW references | Fix all `.main` → `.this` in diagnostic setting and LAW data source | [ ] |
| Critical | Hardcoded admin password / password auth enabled | Set `disable_password_authentication=true` + add `admin_ssh_key` block | [ ] |
| High | Storage not hardened | Add `min_tls_version="TLS1_2"` + `allow_nested_items_to_be_public=false` to storage account | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No NSG on subnets | Add NSG restricting SSH and Slurm ports to known CIDR ranges | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~42% / ~80% | Initial full 5-pillar assessment. Two critical bugs identified: hardcoded password and broken diagnostic references. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The hardcoded admin password with `disable_password_authentication=false` is the most serious gap — it deploys a Slurm head node that any internet host can attempt to SSH into with a known credential. This must be fixed before any deployment.
- The `.main` → `.this` bug is the same pattern seen across multiple DR and HPC patterns — a global search-and-replace across the pattern's `.tf` files will catch all instances.
- Premium FileStorage NFS requires a dedicated subnet with the Microsoft.Storage service endpoint or a private endpoint — plan this alongside the Slurm VNet configuration.
