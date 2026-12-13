# Azure Site Recovery (ASR) — Disaster Recovery Pattern

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview
Azure Site Recovery provides orchestrated replication, failover, and failback for Azure VMs across regions, enabling business continuity with RPOs as low as 30 seconds.

## Architecture

```
Primary Region (eastus2)          Secondary Region (westus2)
┌──────────────────────┐          ┌──────────────────────────────────┐
│  Virtual Network     │          │  Recovery Services Vault (ASR)   │
│  10.0.0.0/16         │──ASR────▶│  ┌──────────────────────────┐    │
│                      │          │  │  Replication Policy (24h) │    │
│  Source VMs          │          │  │  Fabric (primary)         │    │
│  (replicated)        │          │  │  Fabric (secondary)       │    │
└──────────────────────┘          │  │  Protection Containers    │    │
                                  │  │  Container Mapping        │    │
                                  │  └──────────────────────────┘    │
                                  │                                   │
                                  │  Virtual Network (recovery)       │
                                  │  10.1.0.0/16                      │
                                  │                                   │
                                  │  Log Analytics Workspace          │
                                  └──────────────────────────────────┘
```

## Regional application recovery

A three-tier recovery plan boots the database first and checks an acknowledged order before opening the business and web tiers. The local cutover and failback exercise uses independently recoverable database replicas. [Configure and test the regional plan](multitier/README.md)

## Components

| Resource | Purpose |
|---|---|
| Recovery Services Vault | ASR configuration and orchestration host |
| Site Recovery Fabrics | Azure region fabric registration |
| Protection Containers | Container grouping for replicated items |
| Replication Policy | RPO (24h) and snapshot frequency (1h) |
| Container Mapping | Source-to-target container relationship |
| Network Mapping | Source VNet to recovery VNet mapping |
| Log Analytics Workspace | Vault diagnostics and alerting |

## CAF Naming
- Recovery Vault: `rsv-asr-<env>-asr`
- Terraform resource group: `rg-site-recovery-<env>` owns the regional networks and recovery vault.
- VNets: `vnet-asr-<env>-primary` / `vnet-asr-<env>-secondary`
- Log Analytics: `law-asr-<env>-dr`

## Native Terraform vault protection

The native configuration uses Terraform 1.11.0 or later, AzureRM 5.16.0 and AzAPI 2.14.0. Set `ARM_SUBSCRIPTION_ID` for live plans. Terraform reads the vault backup configuration and requires `Enabled` or `AlwaysON`, including when monitoring is off. For an existing deployment, save the state and lock file, then check the vault IDs, retention and protection settings in a refreshed plan. [Vault permissions, upgrade steps and verification](../../devops/backup-disaster-recovery/README.md#recovery-services-vault-soft-delete)

## Adopt the shared resource group

Both Terraform variants manage the existing group at `azurerm_resource_group.secondary`. The group holds resources in both regions. The primary and secondary network locations remain independently configurable. Both legacy resource-group outputs return the same group name. The group keeps its deployed metadata location during adoption.

Save a recoverable state backup, confirm the selected backend and subscription, and compare the IDs from `terraform state show azurerm_resource_group.primary`, `terraform state show azurerm_resource_group.secondary` and `az group show`.

| Bindings before migration | Adoption |
| --- | --- |
| Both point to the same ARM ID | The saved plan should show the primary address being forgotten and the secondary address retaining the group. The shipped `removed` block sets `destroy = false`. |
| Only the primary address owns the intended group | Run `terraform state mv azurerm_resource_group.primary azurerm_resource_group.secondary` in the existing state, then plan. |
| Only the secondary address owns the group | Plan using the existing binding. |
| The group exists without a binding | Import the existing ARM ID at `azurerm_resource_group.secondary` before planning. |
| The addresses refer to different ARM IDs | Identify the owner of each customized group and its resources. Retain the primary group's ownership in the appropriate configuration before applying this consolidation. |

Check the refreshed plan for group, network, vault, identity and workspace replacement. For a customized installation, match the actual regions and resource groups of existing child resources. The native and Azure Verified Modules variants have independent states. Apply the procedure within the variant that owns the resources. [Terraform resource removal without destruction](https://developer.hashicorp.com/terraform/language/state/remove)

## Deployment

### Terraform
```bash
cd devops/site-recovery/terraform
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep

Run this example from the starter folder containing this README.
```bash
az deployment group create \
  --resource-group rg-asr-prod-secondary \
  --template-file bicep/main.bicep \
  --parameters environment=prod
```

## Post-Deploy: Enable VM Replication
After infrastructure is provisioned, enable replication for each VM:
```bash
az site-recovery protected-item create \
  --resource-group rg-asr-prod-secondary \
  --vault-name rsv-asr-prod-asr \
  --fabric-name fabric-primary \
  --protection-container pc-primary \
  --name vm-replicated-01 \
  --policy-id <policy-id>
```

## Tags Applied
| Tag | Value |
|---|---|
| Environment | prod |
| Workload | site-recovery |
| ManagedBy | Terraform / Bicep |
| Owner | platform-team@example.com |
| CostCenter | CC-DR-001 |
| DataClassification | Internal |

## Terraform with Azure Verified Modules

Run `terraform init -backend=false`, `terraform validate` and `terraform test` in [AVM_Terraform](AVM_Terraform/main.tf) with Terraform 1.13.5. The alternative uses Recovery Services vault AVM 1.4.0 and keeps the original resource groups, networking, policies, monitoring toggle and outputs applicable to this starter. Two local mock plans check the vault configuration with monitoring enabled and disabled. AVM usage telemetry has its own switch, `enable_avm_telemetry`, which defaults off. [Published vault module](https://registry.terraform.io/modules/Azure/avm-res-recoveryservices-vault/azurerm/1.4.0)

Use a separate state and resource group for a separate installation. To adopt an existing installation, back up its state, map each existing vault's ARM ID to the corresponding `module.vault_*.azapi_resource.this` address and check backup policies, retention, soft delete and replication in the real plan before applying. The original uses AzureRM vault resources. The module uses AzAPI, so adopting the existing IDs requires a reviewed import and exactly one state owner per vault.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/site-recovery/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/recovery-services/vault 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/recovery-services/vault/0.14.0/avm/res/recovery-services/vault).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.38 | $11.50 | $138.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
