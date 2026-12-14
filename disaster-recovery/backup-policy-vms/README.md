# Policy-driven VM backup

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Terraform and Bicep create a geo-redundant Recovery Services vault, enable cross-region restore and retain soft-delete protection, and schedule a standard VM backup at 02:00 in the configured time zone (UTC by default). The policy retains seven daily points, four Sunday weekly points and 12 first-Sunday monthly points. Monitoring sends vault logs to Log Analytics. Both templates initially enroll zero VMs.

## Independent regional copies

Two security-owned Resource Guards protect separate regional vault workflows. The isolated PostgreSQL restore drill checks the selected point against an independent business checksum. [Configure and exercise the regional copies](independent-copies/README.md)

## Terraform

The native configuration uses Terraform 1.11.0 or later, AzureRM 5.16.0 and AzAPI 2.14.0. Set `ARM_SUBSCRIPTION_ID` for live plans. Terraform reads the vault backup configuration and requires `Enabled` or `AlwaysON`, including when monitoring is off. For an existing deployment, save the state and lock file, then check the vault IDs, retention and protection settings in a refreshed plan. [Vault permissions, upgrade steps and verification](../../devops/backup-disaster-recovery/README.md#recovery-services-vault-soft-delete)

Terraform creates the vault resource group. Authenticate to the intended subscription and preview the default empty enrollment with the versions pinned in [main.tf](terraform/main.tf).

```sh
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform plan -var="location=eastus2"
```

For enrollment, set `vm_ids` to the full resource IDs of the existing VMs. Set `retention_daily_count`, `retention_weekly_count` and `retention_monthly_count` to adjust the policy. Review effects on retained recovery points before shortening retention.

## Bicep

Run in the starter directory. The target resource group must already exist in the intended subscription. Set `location` to the region of the VMs. A new vault must be configured for geo-redundant storage before enrolling the first VM.

```sh
bicep build bicep/main.bicep
python bicep/tests/validate.py --bicep bicep
az deployment group what-if --resource-group <vault-resource-group> --template-file bicep/main.bicep
```

Supply `protectedVms` as a list of distinct resource-group and VM names in the vault subscription and region. Each named VM is enrolled in the new policy. Check whether it already has protection, whether its disk types and security settings support Standard policy and whether the operator can protect it. Preserve existing recovery points when changing vaults or policies. Omitting an enrolled VM from a later incremental Bicep deployment leaves its existing backup configuration in place. Removing Terraform `vm_ids` entries can plan a change to existing protection. Review such changes and the vault retention before applying. Azure charges for protected instances and backup storage. [VM support matrix](https://learn.microsoft.com/en-us/azure/backup/backup-support-matrix-iaas) · [VM backup policies](https://learn.microsoft.com/en-us/azure/backup/backup-azure-arm-userestapi-createorupdatepolicy)

The local Bicep tests evaluate both the empty default and enrollment of two synthetic VMs in different resource groups, including monitoring opt-out. Restore-point creation and cross-region recovery require live Azure verification.

## Terraform with Azure Verified Modules

Run `terraform init -backend=false`, `terraform validate` and `terraform test` in [AVM_Terraform](AVM_Terraform/main.tf) with Terraform 1.13.5. The alternative uses Recovery Services vault AVM 1.4.0 and keeps the original resource groups, networking, policies, monitoring toggle and outputs applicable to this starter. Two local mock plans check the vault configuration with monitoring enabled and disabled. AVM usage telemetry has its own switch, `enable_avm_telemetry`, which defaults off. [Published vault module](https://registry.terraform.io/modules/Azure/avm-res-recoveryservices-vault/azurerm/1.4.0)

Use a separate state and resource group for a separate installation. To adopt an existing installation, back up its state, map each existing vault's ARM ID to the corresponding `module.vault_*.azapi_resource.this` address and check backup policies, retention, soft delete and replication in the real plan before applying. The original uses AzureRM vault resources. The module uses AzAPI, so adopting the existing IDs requires a reviewed import and exactly one state owner per vault.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py disaster-recovery/backup-policy-vms/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/recovery-services/vault 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/recovery-services/vault/0.14.0/avm/res/recovery-services/vault).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
