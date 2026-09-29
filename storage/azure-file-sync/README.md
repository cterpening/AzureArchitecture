# Azure File Sync

Pattern #208 — Azure File Sync for cloud tiering and multi-site file synchronization.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_storage_sync` | Storage Sync Service |
| `azurerm_storage_sync_group` | Sync Group |
| `azurerm_storage_sync_cloud_endpoint` | Cloud Endpoint (Azure Files share) |
| `azurerm_storage_account` | Storage account with file share |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
