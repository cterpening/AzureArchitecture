# Azure Key Vault Advanced (Premium + Private Endpoint)

Pattern #183 — Production-grade Key Vault with Premium SKU, private access, and RBAC authorization.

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
