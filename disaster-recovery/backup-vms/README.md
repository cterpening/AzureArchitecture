# Azure Backup for VMs

Pattern #240 — Deploy a Recovery Services Vault with a daily VM backup policy (30-day daily, 12-week weekly, 12-month monthly retention) and soft delete enabled.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_recovery_services_vault` | RSV with soft delete + system-assigned MSI |
| `azurerm_backup_policy_vm` | Daily backup policy with tiered retention |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | backup-vms |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- Backup window: 02:00 UTC daily
- Retention: 30 daily / 12 weekly / 12 monthly snapshots
- `soft_delete_enabled = true` protects against accidental backup item deletion (14-day recovery window)
- VM protection items are associated via `azurerm_backup_protected_vm` (not included — requires deployed VM)
- System-assigned MSI enables Key Vault CMK integration
