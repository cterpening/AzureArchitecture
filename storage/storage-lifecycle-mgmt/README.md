# Azure Storage Lifecycle Management

An optional separate archive account supports verified binary mainframe offload, restore over SFTP, and conversion of fixed-length EBCDIC and packed-decimal records. [Archive and replicate mainframe files](examples/mainframe/README.md)

## Summary
Azure Blob Storage (GRS, StorageV2) with two lifecycle management rules: tiering blobs to Cool after 30 days, Archive after 90 days, and deleting after 365 days; plus a dedicated logs-prefix rule for 180-day deletion.

## Source
[Storage lifecycle management](https://learn.microsoft.com/en-us/azure/storage/blobs/lifecycle-management-overview)

## Category
storage

## Status
✅ implemented

## Architecture Overview
A GRS StorageV2 account has blob versioning and change feed enabled. A management policy defines two rules: a default tiering rule for all block blobs, and a targeted rule deleting files in `logs/` after 180 days.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_storage_account` | GRS StorageV2 with versioning + change feed |
| `azurerm_storage_management_policy` | Two lifecycle rules (tiering + log cleanup) |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd storage/storage-lifecycle-mgmt
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add `container` filters to restrict rules to specific containers
- Reduce tiering thresholds for more aggressive cost optimisation
- Add archive-to-cold-tier rule for rarely accessed data

## Terraform monitoring upgrade

Terraform exports account transaction metrics and enables read, write and delete logs on the storage service endpoints used by this starter. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)
