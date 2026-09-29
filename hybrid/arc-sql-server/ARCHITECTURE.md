# Architecture — Azure Arc-enabled SQL Server

## Pattern
Centralized SQL Server management across on-premises, edge, and other clouds via Azure Arc.

## Components

```
On-premises SQL Server
  Arc Agent (Windows Service)
       │ HTTPS outbound
       ▼
  Azure Arc (SQL Server resource)
  ├── Microsoft Defender for SQL
  ├── SQL Assessment
  ├── Automated backups
  └── Log Analytics
```

## Key Design Decisions

1. **Log Analytics** collects SQL performance counters and error logs
2. **Defender for SQL** provides vulnerability assessments
3. **Arc agent** — outbound only, no inbound firewall changes
4. **SQL version support** — SQL Server 2012 and later
