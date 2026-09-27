# Architecture: Azure Backup and Disaster Recovery

## Pattern Reference

- **Source**: [Azure Backup](https://learn.microsoft.com/en-us/azure/backup/backup-overview) & [Azure Site Recovery](https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-overview)
- **Category**: DevOps / Business Continuity
- **Pattern ID**: #46

## Components

| Resource | Region | Purpose |
|----------|--------|---------|
| Recovery Services Vault (primary) | Primary | VM backups, backup policies |
| Recovery Services Vault (DR) | Secondary | Site Recovery replicas, failover target |
| Backup Policy: VM Daily | Primary | Daily 23:00 UTC, 30-day/12-week/12-month retention |
| Site Recovery Fabric (primary) | DR vault | Maps primary region for ASR |
| Site Recovery Fabric (DR) | DR vault | Maps DR region for ASR |
| Protection Containers | DR vault | Holds replicated items |
| Log Analytics Workspace | Primary | Backup reports, compliance logging |

## Backup Strategy

```
VM (any subscription region)
  └── Azure Backup Agent (built-in)
       └── Recovery Services Vault (primary)
            ├── Backup Policy: Daily @ 23:00
            ├── Retention: 30 days daily / 12 weeks / 12 months
            └── Soft Delete: 14 days (prevents accidental deletion)
```

## DR Strategy (Site Recovery)

```
VM (Primary Region)
  └── Azure Site Recovery replication (ASR)
       └── Recovery Services Vault (DR Region)
            ├── Protection Container (primary → DR mapping)
            ├── Replication Policy (RPO: 15 min, RTO: ~1 hour)
            └── Recovery Plan (ordered failover steps)
```

## RTO / RPO Targets

| Workload | RPO | RTO |
|----------|-----|-----|
| VM backup (Azure Backup) | 24 hours | 2–4 hours (restore from latest backup) |
| VM replication (ASR) | 15 minutes | ~1 hour (failover) |
| File/folder recovery | N/A | Minutes (item-level restore) |

## Security Design

- **Managed Identity**: System-assigned on both vaults
- **Soft Delete**: 14-day soft delete on both vaults prevents ransomware backup deletion
- **RBAC**: Backup Operator role for backup agents; VM Contributor for failover
- **Diagnostic Logs**: AzureBackupReport and CoreAzureBackup categories to Log Analytics
- **Encryption**: Backup data encrypted at rest with service-managed keys (CMK optional)

## Paired Regions

Microsoft recommends using [Azure paired regions](https://learn.microsoft.com/en-us/azure/reliability/cross-region-replication-azure) for DR:
| Primary | Recommended DR Pair |
|---------|---------------------|
| eastus | westus |
| eastus2 | centralus |
| westeurope | northeurope |
| australiaeast | australiasoutheast |

## CAF Tag Mapping

| Tag | Value |
|-----|-------|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
