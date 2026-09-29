# Architecture — Azure Backup Vault

## Pattern
Modern backup infrastructure using Microsoft.DataProtection API.

## Supported Workloads

| Workload | Policy Type |
|---|---|
| Azure Blobs | Operational (no agent) |
| Managed Disks | Snapshot-based |
| AKS | Namespace-level |
| PostgreSQL Flexible | Log streaming |

## Key Design Decisions

1. GeoRedundant storage for cross-region restore
2. System-assigned identity for backup operations
3. Separate from Recovery Services Vault (ASR/Azure Backup VM)
