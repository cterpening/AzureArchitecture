# Architecture — Pattern #111: Azure Backup + Recovery Services Vault

## Design Decisions

| Decision | Choice | Rationale |
|---|---|---|
| Storage redundancy | GeoRedundant | Protects against regional outage; required for cross-region restore |
| Cross-region restore | Enabled | Allows restore to paired region during primary region failure |
| Immutability default | Disabled | Must be intentionally elevated to Unlocked/Locked in production |
| VM policy schedule | 02:00 UTC daily | Low-traffic window; minimises backup I/O impact |
| VM retention tiers | 30d / 12w / 12m | Matches common compliance baselines (SOC 2, ISO 27001) |
| File share policy | 30d daily only | Simpler retention; extend for compliance if needed |
| Diagnostics | 3 log categories | Covers reports, core events, and job telemetry |

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                      Resource Group                          │
│                                                              │
│  ┌───────────────────────────────────────────────────────┐  │
│  │              Recovery Services Vault                  │  │
│  │              rsv-<base>                               │  │
│  │              GeoRedundant + Cross-Region Restore      │  │
│  │                                                       │  │
│  │  ┌──────────────────────┐  ┌────────────────────────┐ │  │
│  │  │  VM Backup Policy    │  │  File Share Policy     │ │  │
│  │  │  policy-vm-<base>    │  │  policy-fs-<base>      │ │  │
│  │  │  Daily  → 30 days    │  │  Daily → 30 days       │ │  │
│  │  │  Weekly → 12 weeks   │  │  02:00 UTC             │ │  │
│  │  │  Monthly→ 12 months  │  └────────────────────────┘ │  │
│  │  │  02:00 UTC           │                             │  │
│  │  └──────────────────────┘                             │  │
│  └───────────────────────┬───────────────────────────────┘  │
│                          │ Diagnostic logs                   │
│                          ▼                                   │
│  ┌────────────────────────────────────────────────────────┐  │
│  │  Log Analytics Workspace — log-<base>                 │  │
│  │  AzureBackupReport | CoreAzureBackup | BackupJobs     │  │
│  └────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘

  Geo-replication ──► Paired Azure Region (cross-region restore)
```

## CAF Tags

| Tag | Value |
|---|---|
| `Project` | `<projectName>` |
| `Environment` | `<environment>` |
| `Owner` | `<owner>` |
| `CostCenter` | `<costCenter>` |
| `ManagedBy` | `Bicep` |
| `Pattern` | `backup-recovery-vault` |
