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
