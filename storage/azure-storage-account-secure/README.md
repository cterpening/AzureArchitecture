# Azure Storage Account Secure

Pattern #209 — Hardened Azure Storage Account with GRS, private networking, versioning, and access key disabled.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_storage_account` | Hardened GRS storage account |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform monitoring upgrade

Terraform exports account transaction metrics and enables read, write and delete logs on the storage service endpoints used by this starter. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)
