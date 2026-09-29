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
