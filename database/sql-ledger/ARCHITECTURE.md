# Architecture — Azure SQL Ledger

## Pattern #153

## Overview
Azure SQL Ledger uses blockchain-like cryptographic hashing to prove that table data has not been tampered with. Each ledger table update generates a cryptographic hash that is included in a database digest.

## Component Diagram
```
┌─────────────────────────────────────────────────────┐
│  Resource Group                                     │
│                                                     │
│  [ SQL Server (TLS 1.2, System Identity) ]          │
│          │                                          │
│          └─ [ SQL Database (Ledger enabled) ]       │
│                  │                                  │
│                  ├─ Ledger tables (append-only)     │
│                  └─ Database digest                 │
│                         │                           │
│                         └─ [ GRS Storage Account ] │
│                              (digest archive)       │
│                                                     │
│  [ Log Analytics Workspace (90-day retention) ]     │
└─────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Database-level ledger** protects all tables in the database
- **GRS storage** for ledger digests ensures digest availability even in regional outages
- **90-day log retention** supports compliance and forensic investigation windows

## Security Controls
- TLS 1.2 enforced on SQL Server
- System-assigned identity for managed access
- Data classification set to `Confidential` for ledger-protected databases

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
