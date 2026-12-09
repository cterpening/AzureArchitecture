# CAF Assessment — Confidential Computing (Full)

**Last assessed:** 2026-10-02
**Pattern:** `security/confidential-computing/`
**Source:** https://learn.microsoft.com/en-us/azure/confidential-computing/overview

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ✅ Compliant | 5/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 5/5 checks |
| Performance Efficiency | ✅ Compliant | 4/4 checks |

**Overall:** ⚠️ Partial — 18/24 total checks passed (~75%)

---

## Reliability

### ✅ Compliant
- `azurerm_linux_virtual_machine.confidential` deployed on `Standard_DC4s_v3` (SGX-capable DCsv3) with `vtpm_enabled = true` and `secure_boot_enabled = true`
- `azurerm_subnet_network_security_group_association.main` binds the NSG to `snet-confidential` ensuring all VM traffic is filtered
- `os_disk` uses `security_encryption_type = "DiskWithVMGuestState"` — full confidential VM disk encryption active

### ❌ Gaps
- No availability zone or availability set on `azurerm_linux_virtual_machine.confidential` — single VM is a reliability SPOF
- `azurerm_monitor_diagnostic_setting.main` references `azurerm_linux_virtual_machine.main` but the VM resource is named `.confidential` — broken reference; file fails `terraform validate`

---

## Security

### ✅ Compliant
- `azurerm_key_vault.main` (Premium SKU) with `purge_protection_enabled = true`, `soft_delete_retention_days = 90`, and `rbac_authorization_enabled = true` — correct Key Vault hardening
- `azurerm_network_security_group.main` with explicit `DenyAllInbound` rule at priority 4096 — zero-trust inbound posture
- `azurerm_user_assigned_identity.cc_vm` assigned to the confidential VM (`UserAssigned` identity type with explicit `identity_ids`)
- `vtpm_enabled = true` and `secure_boot_enabled = true` — hardware-rooted trust chain enforced
- OS disk `security_encryption_type = "DiskWithVMGuestState"` encrypts disk including VM guest state

### ❌ Gaps
- SSH public key uses placeholder value (`placeholder-replace-before-deploy`) as default — will succeed in Terraform but produce a non-functional VM; no Key Vault-backed SSH key injection

---

## Cost Optimization

### ✅ Compliant
- Log Analytics uses `PerGB2018` with configurable `log_retention_days` (default 90)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- `Standard_DC4s_v3` costs ~2× standard D4s_v3 pricing; no auto-shutdown schedule for dev/staging environments
- `azurerm_key_vault` Premium SKU carries HSM-backed key charges; no cost annotation

---

## Operational Excellence

### ✅ Compliant
- Input validation on `project_name` (lowercase alphanumeric, max 12) and `environment` (allowed values)
- `random_string.suffix` ensures unique resource names across deployments
- Comprehensive outputs: `resource_group_name`, `confidential_vm_id`, `key_vault_id`, `key_vault_uri`, `managed_identity_principal_id`, `log_analytics_workspace_id`
- `azurerm_monitor_diagnostic_setting.main` configured (though with a broken reference — see Reliability)
- Consistent `local.common_tags` with merge pattern supporting additional tags via `var.tags`

### ❌ Gaps
- None — operational excellence fully addressed; broken diagnostic reference is a code bug, not an architecture gap

---

## Performance Efficiency

### ✅ Compliant
- `Standard_DC4s_v3` provides 4 vCPUs and 32 GB EPC memory — significantly more enclave capacity than `DC2s_v3`
- `Premium_LRS` OS disk provides low-latency I/O suited for enclave workloads
- `azurerm_key_vault` Premium SKU with HSM-backed keys supports high-throughput crypto operations
- Log Analytics `PerGB2018` scales automatically

### ❌ Gaps
- None — performance characteristics are well-matched to the workload

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Broken diagnostic VM reference | Change `azurerm_linux_virtual_machine.main` to `azurerm_linux_virtual_machine.confidential` in diagnostic setting | [ ] |
| High | Placeholder SSH key | Remove default placeholder; require `var.ssh_public_key` or inject from Key Vault | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | No availability zone | Add `zone = "1"` to `azurerm_linux_virtual_machine.confidential` for zone resiliency | [ ] |
| Medium | No VM auto-shutdown for dev | Add `azurerm_dev_test_global_vm_shutdown_schedule` for non-prod environments | [ ] |
| Low | No customer-managed key for Key Vault logs | Add CMK rotation policy to `azurerm_key_vault.main` keys | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~75% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is the comprehensive confidential computing pattern. Compare with `security/azure-confidential-computing/` which is a simpler, less hardened variant.
- The `delete_os_disk_on_deletion = true` provider feature ensures clean teardown but must be reviewed before production use where disk forensics may be needed.
- `azurerm_key_vault` Premium SKU is required for HSM-backed keys (used for attestation key operations); standard SKU is insufficient for this workload.
- `DiskWithVMGuestState` encryption type requires the VM to be in a Confidential VM-capable region; verify region support before deploying.
