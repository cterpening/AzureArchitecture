# Azure Site Recovery

Pattern #175 — VM replication and failover across Azure regions using Azure Site Recovery.

## Overview

Azure Site Recovery orchestrates replication, failover, and recovery of workloads and apps. This pattern deploys primary and DR Recovery Services Vaults in separate regions.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Primary RG | `Microsoft.Resources/resourceGroups` | Primary region container |
| DR RG | `Microsoft.Resources/resourceGroups` | DR region container |
| Primary Vault | `Microsoft.RecoveryServices/vaults` | Primary ASR vault |
| DR Vault | `Microsoft.RecoveryServices/vaults` | Secondary ASR vault |

## Usage

```bash
terraform init && terraform apply
```

## References

- [Azure Site Recovery overview](https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-overview)

## Terraform with Azure Verified Modules

Run `terraform init -backend=false`, `terraform validate` and `terraform test` in [AVM_Terraform](AVM_Terraform/main.tf) with Terraform 1.13.5. The alternative uses Recovery Services vault AVM 1.4.0 and keeps the original resource groups, networking, policies, monitoring toggle and outputs applicable to this starter. Two local mock plans check the vault configuration with monitoring enabled and disabled. AVM usage telemetry has its own switch, `enable_avm_telemetry`, which defaults off. [Published vault module](https://registry.terraform.io/modules/Azure/avm-res-recoveryservices-vault/azurerm/1.4.0)

Use a separate state and resource group for a separate installation. To adopt an existing installation, back up its state, map each existing vault's ARM ID to the corresponding `module.vault_*.azapi_resource.this` address and check backup policies, retention, soft delete and replication in the real plan before applying. The original uses AzureRM vault resources. The module uses AzAPI, so adopting the existing IDs requires a reviewed import and exactly one state owner per vault.
