# Azure Backup for VMs

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #240 — Deploy a Recovery Services Vault with a daily VM backup policy (30-day daily, 12-week weekly, 12-month monthly retention) and soft delete enabled.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_recovery_services_vault` | RSV with soft delete + system-assigned MSI |
| `azurerm_backup_policy_vm` | Daily backup policy with tiered retention |

## Native Terraform vault protection

The native configuration uses Terraform 1.11.0 or later, AzureRM 5.16.0 and AzAPI 2.14.0. Set `ARM_SUBSCRIPTION_ID` for live plans. Terraform reads the vault backup configuration and requires `Enabled` or `AlwaysON`, including when monitoring is off. For an existing deployment, save the state and lock file, then check the vault IDs, retention and protection settings in a refreshed plan. [Vault permissions, upgrade steps and verification](../../devops/backup-disaster-recovery/README.md#recovery-services-vault-soft-delete)

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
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
- Azure Backup retains soft-deleted items for the configured period (14 days by default).
- VM protection items are associated via `azurerm_backup_protected_vm` (not included — requires deployed VM)
- System-assigned MSI enables Key Vault CMK integration

## Terraform with Azure Verified Modules

Run `terraform init -backend=false`, `terraform validate` and `terraform test` in [AVM_Terraform](AVM_Terraform/main.tf) with Terraform 1.13.5. The alternative uses Recovery Services vault AVM 1.4.0 and keeps the original resource groups, networking, policies, monitoring toggle and outputs applicable to this starter. Two local mock plans check the vault configuration with monitoring enabled and disabled. AVM usage telemetry has its own switch, `enable_avm_telemetry`, which defaults off. [Published vault module](https://registry.terraform.io/modules/Azure/avm-res-recoveryservices-vault/azurerm/1.4.0)

Use a separate state and resource group for a separate installation. To adopt an existing installation, back up its state, map each existing vault's ARM ID to the corresponding `module.vault_*.azapi_resource.this` address and check backup policies, retention, soft delete and replication in the real plan before applying. The original uses AzureRM vault resources. The module uses AzAPI, so adopting the existing IDs requires a reviewed import and exactly one state owner per vault.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py disaster-recovery/backup-vms/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/recovery-services/vault 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/recovery-services/vault/0.14.0/avm/res/recovery-services/vault).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
