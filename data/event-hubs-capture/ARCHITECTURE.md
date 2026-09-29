# Architecture — Azure Event Hubs Capture to ADLS Gen2

## Pattern #144

## Overview
Event Hubs Capture is a built-in archival feature that writes streaming events to Azure Data Lake Storage Gen2 (or Blob Storage) on a time-or-size trigger, with no external consumer or orchestration required.

## Component Diagram
```
┌──────────────────────────────────────────────────────┐
│  Resource Group                                      │
│                                                      │
│  Producers → [ Event Hub Namespace (Standard) ]      │
│                    │                                 │
│                    │  Capture (Avro)                 │
│                    ▼                                 │
│              [ ADLS Gen2 ]                           │
│              └─ /capture/                            │
│                 {NS}/{EH}/{Partition}/{DateTime}      │
│                                                      │
│  [ Log Analytics Workspace ]                         │
│    ← Archive + Operational logs                      │
└──────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Standard SKU** required for Capture feature
- **ADLS Gen2 (HNS)** enables Delta Lake / Parquet processing downstream
- **Avro encoding** preserves schema and is compact for time-series data
- Capture runs every 5 min (300 s) or 300 MB, whichever comes first

## Security Controls
- Event Hubs namespace uses system-assigned identity
- ADLS Gen2 account has public blob access disabled
- TLS 1.2 enforced on storage

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
