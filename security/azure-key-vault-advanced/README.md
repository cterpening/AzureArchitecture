# Azure Key Vault Advanced (Premium + Private Endpoint)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #183 — Production-grade Key Vault with Premium SKU, private access, and RBAC authorization.

The [certificate lifecycle example](certificate-lifecycle/README.md) enrolls and renews TLS certificates with a nonintegrated Windows CA. It includes private vault access, a hybrid Automation runbook, near-expiry events and scheduled reconciliation.

## Overview

This pattern deploys a hardened Key Vault: Premium SKU (HSM-backed keys), purge protection, 90-day soft delete, RBAC authorization, and network-deny-all with private endpoint.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Key Vault (Premium) | `Microsoft.KeyVault/vaults` | Secrets, keys, certs |

## References

- [Key Vault overview](https://learn.microsoft.com/en-us/azure/key-vault/general/overview)
- [Key Vault security](https://learn.microsoft.com/en-us/azure/key-vault/general/security-features)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-keyvault-vault 0.13.2](https://registry.terraform.io/modules/Azure/avm-res-keyvault-vault/azurerm/0.13.2). The AVM index marks this published release Orphaned. After initialization, run `python scripts/avm_terraform_plans.py security/azure-key-vault-advanced/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py security/azure-key-vault-advanced/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/key-vault/vault 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/key-vault/vault/0.15.0/avm/res/key-vault/vault). For new vaults the tenantId must match the subscription tenant. Use the original for bringing an existing vault across directories. The module keeps the vault private, with purge protection, RBAC and 90-day soft deletion.

## AVM compatibility

**Bicep.** Fresh vaults in the deployment subscription tenant. The retained tenantId input must equal that tenant and a mismatched GUID is rejected before creating the vault. Use the original for updates to existing vaults during a directory or subscription transfer. [Source 1](https://learn.microsoft.com/en-us/azure/key-vault/general/move-subscription)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Logs or secrets only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Logs or secrets only | $0.45 | $13.83 | $165.96 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
