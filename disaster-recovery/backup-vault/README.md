# Azure Backup Vault

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #176 — Modern backup vault (Microsoft.DataProtection) for Azure Blobs, Disks, and AKS.

## Overview

Azure Backup Vault is the newer backup infrastructure (distinct from Recovery Services Vault). It supports Azure Blobs, Managed Disks, AKS, and PostgreSQL flexible server backup policies.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |
| Backup Vault | `Microsoft.DataProtection/backupVaults` | Vault |
| Blob Policy | `azurerm_data_protection_backup_policy_blob_storage` | Blob retention |

## Upgrading native Terraform

The native Terraform starter uses Terraform 1.11.0 or later and AzureRM 5.16.0. Its blob policy retains 30 days of operational backup in the source storage account. Set `ARM_SUBSCRIPTION_ID` for the target subscription. Before applying an upgrade, inspect a refreshed plan for the current vault ID, blob policy ID, 30-day operational rule, and any proposed replacement. Check the existing backup instances and available recovery points before changing a deployed policy. [Former retention argument](https://github.com/hashicorp/terraform-provider-azurerm/blob/v3.117.1/website/docs/r/data_protection_backup_policy_blob_storage.html.markdown#arguments-reference) · [Provider upgrade steps](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## References

- [Azure Backup Vault overview](https://learn.microsoft.com/en-us/azure/backup/backup-vault-overview)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-dataprotection-backupvault 1.2.0](https://registry.terraform.io/modules/Azure/avm-res-dataprotection-backupvault/azurerm/1.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py disaster-recovery/backup-vault/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/data-protection/backup-vault 0.13.4](https://github.com/Azure/bicep-registry-modules/tree/avm/res/data-protection/backup-vault/0.13.4/avm/res/data-protection/backup-vault).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
