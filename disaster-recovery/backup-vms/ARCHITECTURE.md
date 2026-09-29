# Architecture — Azure Backup for VMs

## Overview

Azure Backup for VMs uses the Recovery Services Vault (RSV) to take application-consistent snapshots of Azure IaaS VMs. It supports daily, weekly, monthly, and yearly retention tiers, soft delete protection, and cross-region restore (CRR).

## Architecture Diagram

```
┌──────────────────────────────────────────────────────────────┐
│  Resource Group: rg-backup-vms-dev                           │
│                                                              │
│  ┌────────────────────────────────────────────────────────┐  │
│  │  Recovery Services Vault: rsv-backup-vms-dev           │  │
│  │  SKU: Standard | Soft Delete: Enabled                  │  │
│  │  MSI: SystemAssigned                                   │  │
│  │                                                        │  │
│  │  ┌──────────────────────────────────────────────────┐  │  │
│  │  │  Backup Policy: bkpol-vm-daily-dev               │  │  │
│  │  │  Schedule: Daily @ 02:00 UTC                     │  │  │
│  │  │  Retention:                                      │  │  │
│  │  │    Daily:   30 restore points                    │  │  │
│  │  │    Weekly:  12 restore points (Sunday)           │  │  │
│  │  │    Monthly: 12 restore points (1st Sunday)       │  │  │
│  │  └──────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────┘
         │ Backup agent
         ▼
  Protected VMs (same/cross region)
  [azurerm_backup_protected_vm → associates VMs with policy]
```

## Components

### Recovery Services Vault
- Single vault for both VM Backup and Site Recovery
- Soft delete: 14-day retention after VM protection item deletion
- Standard SKU: LRS for vault storage (GRS optional)
- System-assigned MSI for CMK encryption via Key Vault

### Backup Policy
- **Frequency**: Daily at 02:00 UTC (low-traffic window)
- **Daily retention**: 30 points (1 month of daily backups)
- **Weekly retention**: 12 points × Sunday (3 months of weekly)
- **Monthly retention**: 12 points × 1st Sunday (1 year monthly)

### VM Protection
- Associate VMs via `azurerm_backup_protected_vm` referencing this vault + policy
- Application-consistent snapshots for Windows (VSS) and Linux (pre/post scripts)
- Instant restore from snapshot (within 2 days) or from vault tier

## Retention Tier Model

```
Days 1–2:   Instant restore tier (snapshot on disk) — fastest recovery
Days 3–30:  Vault standard tier (LRS/GRS copy) — daily recovery
Weeks 5–16: Weekly tier
Months 2–13: Monthly tier
```

## Security Controls

| Control | Implementation |
|---|---|
| Soft delete | 14-day protection against accidental deletion |
| Identity | System-assigned MSI |
| Encryption | Platform-managed (CMK upgradeable via Key Vault) |
| RBAC | Backup Operator / Backup Reader roles |
| Immutability | RSV immutable vault option (not enabled by default) |

## References

- [Azure Backup for VMs](https://learn.microsoft.com/en-us/azure/backup/backup-azure-vms-introduction)
- [Recovery Services Vault](https://learn.microsoft.com/en-us/azure/backup/backup-azure-recovery-services-vault-overview)
- [Backup policy management](https://learn.microsoft.com/en-us/azure/backup/backup-azure-manage-vms)
