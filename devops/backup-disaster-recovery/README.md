# Azure Backup and Disaster Recovery

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The original Terraform starter uses AzureRM 4.81.0 so both Recovery Services vaults can keep `soft_delete_enabled = true`. AzureRM 5 removed that setting. The monitor diagnostic settings use `enabled_metric` on the tested 4.x release.

## Overview

Deploys a complete **Azure Backup and Disaster Recovery** solution with dual Recovery Services Vaults across primary and secondary regions, an Azure VM Backup Policy (daily/weekly/monthly retention), and Azure Site Recovery infrastructure for VM replication failover.

## Architecture

```
Primary Region (eastus)                    DR Region (westus)
├── Resource Group                          ├── Resource Group (DR)
│   ├── Recovery Services Vault (primary)   │   ├── Recovery Services Vault (DR)
│   │   └── Backup Policy: VM Daily         │   │   ├── Site Recovery Fabric (primary)
│   └── Log Analytics Workspace             │   │   ├── Site Recovery Fabric (DR)
│                                           │   │   ├── Protection Container (primary)
│                                           │   │   └── Protection Container (DR)
```

## CAF Compliance

| Check | Status |
|-------|--------|
| Naming convention (rsv-, bp-, log-) | ✅ |
| All 6 mandatory tags | ✅ |
| System-assigned managed identity on vaults | ✅ |
| Soft delete enabled on vaults | ✅ |
| Diagnostic settings → Log Analytics | ✅ |
| Dual-region (primary + DR) | ✅ |

## Usage

### Terraform

```hcl
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=mybkup" \
  -var="location=eastus" \
  -var="dr_location=westus"
terraform -chdir=terraform apply -var="project_name=mybkup"
```

### Bicep

```bash
az group create --name rg-mybkup-prod --location eastus
az deployment group create \
  --resource-group rg-mybkup-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=mybkup drLocation=westus
```

## Variables

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `project_name` | string | — | Project name (lowercase alphanumeric, max 12) |
| `environment` | string | `prod` | dev / staging / prod |
| `location` | string | `eastus` | Primary Azure region |
| `dr_location` | string | `westus` | DR Azure region (paired region recommended) |
| `backup_retention_days` | number | `30` | Daily backup retention in days |
| `backup_weekly_count` | number | `12` | Weekly backup count |
| `backup_monthly_count` | number | `12` | Monthly backup count |
| `log_retention_days` | number | `90` | Log Analytics retention |

## References

- [Azure Backup documentation](https://learn.microsoft.com/en-us/azure/backup/backup-overview)
- [Azure Site Recovery overview](https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-overview)
- [Business continuity architecture](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/business-continuity-compliance-automation)
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)

## Terraform with Azure Verified Modules

Run `terraform init -backend=false`, `terraform validate` and `terraform test` in [AVM_Terraform](AVM_Terraform/main.tf) with Terraform 1.13.5. The alternative uses Recovery Services vault AVM 1.4.0 and keeps the original resource groups, networking, policies, monitoring toggle and outputs applicable to this starter. Two local mock plans check the vault configuration with monitoring enabled and disabled. AVM usage telemetry has its own switch, `enable_avm_telemetry`, which defaults off. [Published vault module](https://registry.terraform.io/modules/Azure/avm-res-recoveryservices-vault/azurerm/1.4.0)

Use a separate state and resource group for a separate installation. To adopt an existing installation, back up its state, map each existing vault's ARM ID to the corresponding `module.vault_*.azapi_resource.this` address and check backup policies, retention, soft delete and replication in the real plan before applying. The original uses AzureRM vault resources. The module uses AzAPI, so adopting the existing IDs requires a reviewed import and exactly one state owner per vault.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/backup-disaster-recovery/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/recovery-services/vault 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/recovery-services/vault/0.14.0/avm/res/recovery-services/vault).
