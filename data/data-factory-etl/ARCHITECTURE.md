# Architecture — Azure Data Factory ETL Pipeline

## Design Goals

| Goal | Mechanism |
|---|---|
| Managed ETL orchestration | Azure Data Factory pipelines + triggers |
| Credential-free access | System-assigned managed identity + RBAC |
| Data zone separation | Raw (landing) and Curated storage accounts |
| Relational destination | Azure SQL Database |
| Observability | Pipeline/Activity/Trigger run logs → Log Analytics |

## Data Flow Diagram

```
External Sources
(on-prem, SaaS, APIs)
        │
        ▼ Copy Activity (Ingest)
┌───────────────────────┐
│  ADLS Gen2 - Raw      │
│  straw<project>/      │
│  landing/             │
└───────────┬───────────┘
            │ Data Flow / Mapping DF
            ▼ (Transform)
┌───────────────────────┐
│  ADLS Gen2 - Curated  │
│  stcurated<project>/  │
│  curated/             │
└───────────┬───────────┘
            │ Copy Activity (Load)
            ▼
┌───────────────────────┐
│  Azure SQL Database   │
│  sqldb-<project>      │
│  Standard S1          │
└───────────────────────┘
```

## ADF Component Model

| Component | Purpose |
|---|---|
| Linked Service — Key Vault | Resolves secrets for other linked services |
| Linked Service — Raw Storage | Source for Copy Activities |
| Linked Service — Curated Storage | Sink for transformation outputs |
| RBAC — Storage Blob Data Contributor | ADF identity access to both storage accounts |
| RBAC — Key Vault Secrets User | ADF identity reads credentials |
| Global Parameter — environment | Passed to all pipelines for branching logic |

## Diagnostic Coverage

| Log Category | Purpose |
|---|---|
| `ActivityRuns` | Individual activity-level execution records |
| `PipelineRuns` | Pipeline-level start/end/status |
| `TriggerRuns` | Trigger firing history |

## Security Design

- No connection strings in code — all credentials stored in Key Vault
- Managed identity eliminates static keys for storage
- SQL Server uses AAD admin; SQL auth available as fallback
- TLS 1.2 minimum on all endpoints

## Extension Points

1. **Self-hosted IR** — connect to on-premises SQL Server, SAP, or file shares
2. **Schedule Trigger** — daily batch using `azurerm_data_factory_trigger_schedule`
3. **Tumbling Window Trigger** — watermark-based incremental loads
4. **Private endpoints** — lock down ADF, storage, and SQL to VNet

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
