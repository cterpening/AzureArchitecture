# Architecture — Azure Databricks Delta Lake

## Design Goals

| Goal | Mechanism |
|---|---|
| Scalable analytics | Azure Databricks Premium clusters |
| Data quality tiers | Bronze / Silver / Gold medallion in ADLS Gen2 |
| Network isolation | VNet injection with subnet delegation |
| Credential management | Key Vault secret scope |
| Observability | Cluster + DBFS + account audit logs |

## Medallion Architecture

```
External Sources
      │
      ▼ Ingest (raw, as-is)
┌──────────────────┐
│  Bronze Container│  Raw data — no transformations
│  ADLS Gen2 HNS   │  Append-only, long retention
└────────┬─────────┘
         │ Clean + Validate
         ▼
┌──────────────────┐
│  Silver Container│  Cleansed, conformed, de-duped
│  ADLS Gen2 HNS   │  Delta Lake format, time-travel enabled
└────────┬─────────┘
         │ Aggregate + Enrich
         ▼
┌──────────────────┐
│  Gold Container  │  Business-ready aggregates
│  ADLS Gen2 HNS   │  Serving layer for BI + ML
└──────────────────┘
```

## Network Design

```
VNet 10.10.0.0/16
  │
  ├── snet-dbw-public 10.10.1.0/24 (delegated)
  │     Databricks driver + cluster control plane
  │
  └── snet-dbw-private 10.10.2.0/24 (delegated)
        Databricks worker nodes
```

- Both subnets have NSG attached (required by Databricks)
- VNet injection prevents clusters from using shared Databricks-managed network

## Security Design

| Control | Implementation |
|---|---|
| Network isolation | VNet injection, no public cluster IPs in dev (configurable) |
| Storage access | RBAC `Storage Blob Data Contributor` on Delta storage |
| Secrets | Key Vault RBAC mode, workspace identity as reader |
| Encryption | ADLS Gen2 and Databricks encrypted at rest by default |

## Diagnostic Coverage

| Log Category | Purpose |
|---|---|
| `clusters` | Cluster create/start/stop/terminate |
| `dbfs` | DBFS mount and file operations |
| `accounts` | User login, group, and permission events |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
