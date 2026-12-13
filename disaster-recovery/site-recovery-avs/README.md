# Azure Site Recovery for AVS

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #241 — Deploy Azure Site Recovery infrastructure (RSV, replication policy, fabrics, protection containers, and container mapping) for disaster recovery of AVS VMware workloads to a secondary region.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group.secondary` | Owns the recovery resources for both regions |
| `azurerm_recovery_services_vault` | RSV in secondary region for ASR |
| `azurerm_site_recovery_replication_policy` | VMware replication policy (24h retention, 1h app-consistent) |
| `azurerm_site_recovery_fabric` × 2 | ASR fabric for primary and secondary regions |
| `azurerm_site_recovery_protection_container` × 2 | Protection containers in each fabric |
| `azurerm_site_recovery_protection_container_mapping` | Maps primary → secondary with replication policy |

## Native Terraform vault protection

The native configuration uses Terraform 1.11.0 or later, AzureRM 5.16.0 and AzAPI 2.14.0. Set `ARM_SUBSCRIPTION_ID` for live plans. Terraform reads the vault backup configuration and requires `Enabled` or `AlwaysON`, including when monitoring is off. For an existing deployment, save the state and lock file, then check the vault IDs, retention and protection settings in a refreshed plan. [Vault permissions, upgrade steps and verification](../../devops/backup-disaster-recovery/README.md#recovery-services-vault-soft-delete)

Both Terraform variants keep a single owner for `rg-site-recovery-avs-<env>`. Before upgrading a deployed starter, compare both former resource-group bindings and confirm the vault and workspace regions. [State adoption for Site Recovery](../../devops/site-recovery/README.md#adopt-the-shared-resource-group)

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
| Workload | asr-avs |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- AVS workloads use the VMware Site Recovery Manager (SRM) integration with ASR
- AVS private cloud must be provisioned separately (see pattern #233)
- `application_consistent_snapshot_frequency_in_minutes = 60` ensures hourly VSS-consistent points
- Individual VM protection is configured via SRM within the AVS portal after infrastructure setup

## Terraform with Azure Verified Modules

Run `terraform init -backend=false`, `terraform validate` and `terraform test` in [AVM_Terraform](AVM_Terraform/main.tf) with Terraform 1.13.5. The alternative uses Recovery Services vault AVM 1.4.0 and keeps the original resource groups, networking, policies, monitoring toggle and outputs applicable to this starter. Two local mock plans check the vault configuration with monitoring enabled and disabled. AVM usage telemetry has its own switch, `enable_avm_telemetry`, which defaults off. [Published vault module](https://registry.terraform.io/modules/Azure/avm-res-recoveryservices-vault/azurerm/1.4.0)

Use a separate state and resource group for a separate installation. To adopt an existing installation, back up its state, map each existing vault's ARM ID to the corresponding `module.vault_*.azapi_resource.this` address and check backup policies, retention, soft delete and replication in the real plan before applying. The original uses AzureRM vault resources. The module uses AzAPI, so adopting the existing IDs requires a reviewed import and exactly one state owner per vault.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py disaster-recovery/site-recovery-avs/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/recovery-services/vault 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/recovery-services/vault/0.14.0/avm/res/recovery-services/vault).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.38 | $11.50 | $138.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
