# Architecture — Azure SQL Hyperscale

## Design Decisions

- **Hyperscale Service Tier Architecture**: Decouples compute nodes from the distributed storage tier. Features a highly distributed multi-tier architecture with separate caching page servers, log service, and long-term Azure storage.
- **Dynamic Auto-Scaling Storage**: Storage grows on demand up to 100+ TB without pre-provisioning storage space or hitting performance ceilings associated with traditional single-instance databases.
- **Dedicated Read Replicas**: Allows provisioned read scale-out replicas (0–4) that query the shared multi-tier page servers without competing for primary compute resources.
- **Azure AD / Entra ID Administrator**: Uses modern identity-driven database administration by binding the deploying principal's Object ID to the SQL logical server.
- **Deep Database Observability**: Direct database-level diagnostic streaming covering Query Store metrics, Automatic Tuning recommendations, and Wait Statistics into Log Analytics.

## Hyperscale Tier Architecture

```
Application Clients (Read/Write)                Reporting / Analytics (Read-Only)
            │                                                      │
            ▼                                                      ▼
┌───────────────────────────────┐              ┌───────────────────────────────┐
│     Primary Compute Node      │              │      Read-Scale Replicas      │
│     (Read / Write Engine)     │              │    (Up to 4 Read Replicas)    │
└──────────────┬────────────────┘              └───────────────┬───────────────┘
               │ Transaction Log                               │
               ▼                                               │ Read Pages
┌───────────────────────────────┐                              │
│       Log Service (LS)        ├──────────────────────────────┤
└──────────────┬────────────────┘                              │
               │ Log Records                                   │
               ▼                                               ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│                    Page Servers Tier (Local SSD Cache)                       │
│      [ Page Server 1 ]       [ Page Server 2 ]       [ Page Server N ]       │
└──────────────────────────────────────┬───────────────────────────────────────┘
                                       │ Snapshot Storage
                                       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│                Azure Standard Storage (Geo-Redundant Backup)                 │
└──────────────────────────────────────────────────────────────────────────────┘
```

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
