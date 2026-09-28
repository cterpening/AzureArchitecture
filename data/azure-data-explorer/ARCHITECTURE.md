# Architecture — Azure Data Explorer (Kusto) Analytics

## Design Goals

| Goal | Mechanism |
|---|---|
| Real-time analytics | ADX streaming ingest from Event Hub |
| Interactive queries | KQL at sub-second latency on hot cache |
| Cost-efficient storage | Hot/cold cache separation per database |
| Data pipeline | ADLS Gen2 for batch ingest and export |
| Observability | Ingestion success/failure logs → Log Analytics |

## Ingestion Architecture

```
IoT Devices / Telemetry Sources
            │
            │ HTTPS / AMQP
            ▼
┌──────────────────────────────┐
│  Event Hub Standard          │
│  telemetry-ingest (4 parts)  │
└──────────────┬───────────────┘
               │ ADX Data Connection (RBAC Data Receiver)
               ▼
┌──────────────────────────────────────────┐
│  Azure Data Explorer Cluster             │
│  adx<project><env>                       │
│                                          │
│  ┌──────────────────┐ ┌───────────────┐  │
│  │  telemetry DB    │ │  logs DB      │  │
│  │  Hot: 7d         │ │  Hot: 3d      │  │
│  │  Soft del: 31d   │ │  Soft del:14d │  │
│  │  KQL analytics   │ │  KQL queries  │  │
│  └──────────────────┘ └───────────────┘  │
└──────────────┬───────────────────────────┘
               │ Blob Ingest / Export
               ▼
┌──────────────────────────────┐
│  ADLS Gen2 Storage           │
│  stadx<project>              │
└──────────────────────────────┘
```

## Cache Strategy

| Tier | Storage | Performance |
|---|---|---|
| Hot cache | SSD (in-cluster) | Sub-second query response |
| Cold cache | Standard HDD | Seconds–minutes query response |
| Soft delete | Logical delete | Data recoverable within period |

## KQL Example Queries

```kql
// Top 10 devices by event count (last hour)
telemetry
| where ingestion_time() > ago(1h)
| summarize count() by device_id
| top 10 by count_

// Ingestion failures in last 24h
.show commands
| where StartedOn > ago(24h) and State == "Failed"
```

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
