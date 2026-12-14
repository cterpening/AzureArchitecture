# Pattern #111 — Azure Backup + Recovery Services Vault

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure Backup with Recovery Services Vault (GeoRedundant, cross-region restore), VM
backup policy (30d daily, 12w weekly, 12m monthly), and file share backup policy
(30d daily). Provides a production-ready backup foundation with diagnostic logging to
Log Analytics covering backup reports, core backup events, and job telemetry.

## Source

<https://learn.microsoft.com/en-us/azure/backup/backup-overview>

## Category

DevOps / Business Continuity

## Implementation Status

| Layer        | Terraform (`terraform/main.tf`) | Bicep (`bicep/main.bicep`) |
|--------------|:---------------------:|:--------------------------:|
| IaC          | ✅                    | ✅                         |
| README       | ✅                    | ✅                         |
| ARCHITECTURE | ✅                    | ✅                         |

## Architecture Overview

A Recovery Services Vault is deployed with GeoRedundant storage and cross-region restore
enabled, satisfying RPO requirements for regional failures. Two backup policies are
registered: a VM policy with granular tiered retention (daily 30d → weekly 12w → monthly
12m) scheduled at 02:00 UTC, and a file share policy with 30-day daily retention on the
same schedule. Diagnostic logs flow to a Log Analytics workspace, enabling backup
compliance reports and alerting on job failures.

## Deployed Resources

| Resource Type | Name Pattern | Purpose |
|---|---|---|
| Log Analytics Workspace | `log-<base>` | Backup job and health log retention |
| Recovery Services Vault | `rsv-<base>` | GeoRedundant vault with cross-region restore |
| Backup Policy (VM) | `policy-vm-<base>` | Daily/weekly/monthly VM retention schedule |
| Backup Policy (File Share) | `policy-fs-<base>` | 30-day daily file share retention |
| Diagnostic Setting | `diag-<base>` | AzureBackupReport, CoreAzureBackup, Jobs logs |

## Prerequisites

- Azure subscription with `Microsoft.RecoveryServices` provider registered
- Azure CLI ≥ 2.53 or Bicep CLI ≥ 0.22
- Resource group created before deployment
- VMs and Storage Accounts to protect must be created separately; this pattern creates policies only

## Native Terraform vault protection

The native configuration uses Terraform 1.11.0 or later, AzureRM 5.16.0 and AzAPI 2.14.0. Set `ARM_SUBSCRIPTION_ID` for live plans. Terraform reads the vault backup configuration and requires `Enabled` or `AlwaysON`, including when monitoring is off. For an existing deployment, save the state and lock file, then check the vault IDs, retention and protection settings in a refreshed plan. [Vault permissions, upgrade steps and verification](../../devops/backup-disaster-recovery/README.md#recovery-services-vault-soft-delete)

## Usage

```bash
az deployment group create \
  --resource-group rg-<project>-<env> \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp environment=prod resourceSuffix=001 \
               owner=team@example.com costCenter=CC-123
```

## Customization

| Parameter | Default | Notes |
|---|---|---|
| `immutabilityState` | `Disabled` | Set to `Unlocked` then `Locked` for ransomware protection |
| `logRetentionDays` | `90` | Extend to 365 for compliance frameworks |

## Operational Considerations

- Backup policies are created but not applied; use `az backup protection enable-for-vm` or Terraform `azurerm_backup_protected_vm` to associate VMs.
- Cross-region restore is only available for GeoRedundant vaults and adds restore time.
- Monitor `CoreAzureBackup` logs for failed backup jobs; set up an alert rule on job status.
- Immutability set to `Locked` cannot be reverted; test with `Unlocked` first.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Recovery Services Vault charges per protected instance and per GB of backup storage.
- GeoRedundant storage doubles the storage cost compared to LocallyRedundant.
- Cross-region restore incurs additional data transfer charges on restore operations.
- 90-day retention across daily + weekly + monthly tiers increases stored data volume.

## Security Considerations

- Enable `immutabilityState: Locked` in production to prevent ransomware from deleting backups.
- Soft-delete is enabled by default on Recovery Services Vaults (14-day retention for deleted items).
- Restrict vault access via RBAC; use `Backup Contributor` role rather than `Contributor`.
- Consider enabling MUA (Multi-User Authorization) for critical vault operations.

## Known Gaps

- No VM or file share backup protection resources (policy associations) — those require knowing target resource IDs at deploy time.
- No alert rule configured for backup job failures; extend with `Microsoft.Insights/scheduledQueryRules`.
- Yearly retention tier not configured; add `yearlySchedule` to VM policy if required.

## Next Steps

- Associate VMs with the VM backup policy using `Microsoft.RecoveryServices/vaults/backupFabrics/protectionContainers/protectedItems`.
- Add a yearly retention tier to the VM backup policy for long-term archival.
- Configure a log alert on `CoreAzureBackup` for `OperationName == "Backup"` with status `Failed`.
- Enable Multi-User Authorization (MUA) on the vault for additional ransomware protection.

## Terraform with Azure Verified Modules

Run `terraform init -backend=false`, `terraform validate` and `terraform test` in [AVM_Terraform](AVM_Terraform/main.tf) with Terraform 1.13.5. The alternative uses Recovery Services vault AVM 1.4.0 and keeps the original resource groups, networking, policies, monitoring toggle and outputs applicable to this starter. Two local mock plans check the vault configuration with monitoring enabled and disabled. AVM usage telemetry has its own switch, `enable_avm_telemetry`, which defaults off. [Published vault module](https://registry.terraform.io/modules/Azure/avm-res-recoveryservices-vault/azurerm/1.4.0)

Use a separate state and resource group for a separate installation. To adopt an existing installation, back up its state, map each existing vault's ARM ID to the corresponding `module.vault_*.azapi_resource.this` address and check backup policies, retention, soft delete and replication in the real plan before applying. The original uses AzureRM vault resources. The module uses AzAPI, so adopting the existing IDs requires a reviewed import and exactly one state owner per vault.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/backup-recovery-vault/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/recovery-services/vault 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/recovery-services/vault/0.14.0/avm/res/recovery-services/vault).
