# CAF Assessment — Azure Confidential Computing (Simple)

Historical assessment of the earlier image. The active Terraform and Bicep now pair Intel SGX DCsv3 with Ubuntu 22.04 Gen2. See the [current image decision and attestation prerequisites](../README.md).

**Last assessed:** 2026-10-02
**Pattern:** `security/azure-confidential-computing/`
**Source:** https://learn.microsoft.com/en-us/azure/confidential-computing/overview

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 12/24 total checks passed (~50%)

---

## Reliability

### ✅ Compliant
- `azurerm_linux_virtual_machine.sgx` deployed on `Standard_DC2s_v3` — an Intel SGX-capable DCsv3 SKU that supports hardware-based confidential enclaves
- `azurerm_subnet.confidential` isolates the SGX VM on a dedicated `10.0.1.0/24` network segment

### ❌ Gaps
- `disable_password_authentication = false` with a hard-coded password (`P@ssw0rd1234!`) — VM is insecure and will fail prod hardening requirements; no SSH key configured
- No availability set or zone assignment on `azurerm_linux_virtual_machine.sgx` — single VM is a SPOF
- Broken resource references: `azurerm_log_analytics_workspace.main` and `azurerm_monitor_diagnostic_setting.main` reference `azurerm_resource_group.main` but only `.this` is declared — file fails `terraform validate`

---

## Security

### ✅ Compliant
- `azurerm_linux_virtual_machine.sgx` uses `identity { type = "SystemAssigned" }` — managed identity eliminates credential storage
- `source_image_reference` uses the Ubuntu Confidential VM image (`0001-com-ubuntu-confidential-vm-focal / 20_04-lts-cvm`) — correct CVM base image
- `azurerm_monitor_diagnostic_setting.main` configured with `allLogs` and `AllMetrics`

### ❌ Gaps
- Hard-coded `admin_password = "P@ssw0rd1234!"` with `disable_password_authentication = false` — critical credential exposure
- No `azurerm_key_vault` — SGX attestation tokens and application secrets have no secure store
- No `azurerm_network_security_group` — the confidential subnet has no inbound/outbound rules; `azurerm_subnet.confidential` is unprotected
- No private endpoint or network isolation for the VM management plane; no `azurerm_bastion_host` for secure access

---

## Cost Optimization

### ✅ Compliant
- `azurerm_log_analytics_workspace.main` uses `PerGB2018` (consumption-based) SKU

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- `Standard_DC2s_v3` SGX VMs are ~2× the cost of equivalent general-purpose SKUs; no cost annotation or shutdown schedule for dev environments
- No auto-shutdown policy (`azurerm_dev_test_global_vm_shutdown_schedule`) for non-production VM

---

## Operational Excellence

### ✅ Compliant
- All resources tagged with `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`
- `azurerm_monitor_diagnostic_setting.main` ships VM logs to Log Analytics
- `azurerm_virtual_network.this` and `azurerm_subnet.confidential` named consistently
- Terraform provider version pinned to `~> 3.0`

### ❌ Gaps
- Broken cross-reference (`azurerm_resource_group.main` vs `.this`) prevents successful `terraform validate`

---

## Performance Efficiency

### ✅ Compliant
- `Standard_DC2s_v3` supports SGX EPC memory for enclave workloads
- `Premium_LRS` OS disk provides low-latency storage appropriate for enclave I/O

### ❌ Gaps
- No EPC memory sizing guidance — `Standard_DC2s_v3` provides 4 GB EPC; larger workloads may need `DC8s_v3` (56 GB EPC)
- No Azure Monitor VM Insights (`azurerm_monitor_data_collection_rule`) configured for performance baselines

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Hard-coded admin password | Remove `admin_password`, set `disable_password_authentication = true`, add `admin_ssh_key` block | [ ] |
| High | Broken resource references | Align all references to use `azurerm_resource_group.this` | [ ] |
| High | No NSG on confidential subnet | Add `azurerm_network_security_group` with deny-all inbound and associate to `snet-confidential` | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | No Key Vault | Add `azurerm_key_vault` (Premium SKU) for attestation keys and application secrets | [ ] |
| Medium | No Bastion / secure access | Add `azurerm_bastion_host` or restrict SSH to management CIDR only | [ ] |
| Low | No VM auto-shutdown for dev | Add `azurerm_dev_test_global_vm_shutdown_schedule` for `dev` environment | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~50% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is the simpler `azure-confidential-computing` pattern. See `security/confidential-computing/` for the more complete implementation with Key Vault, NSG, vTPM, and Secure Boot.
- The hard-coded password (`P@ssw0rd1234!`) is a security blocker that must be resolved before this pattern can be used in any environment.
- SGX support requires the datacenter SKU (`DCsv3` family) and is only available in select regions; confirm availability in the target region before deploying.
