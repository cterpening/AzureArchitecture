# Architecture — Azure Storage Lifecycle Management

## Pattern #154

## Overview
Storage lifecycle management automatically tiers and deletes blobs based on age or last-access time, reducing storage costs without manual intervention.

## Component Diagram
```
┌──────────────────────────────────────────────────────┐
│  Resource Group                                      │
│                                                      │
│  [ StorageV2 (GRS, TLS 1.2) ]                        │
│      Versioning + Change Feed enabled                │
│          │                                           │
│          └─ [ Management Policy ]                    │
│                  │                                   │
│                  ├─ Rule: all blockBlobs              │
│                  │   Day  0: Hot                     │
│                  │   Day 30: Cool                    │
│                  │   Day 90: Archive                 │
│                  │   Day365: Delete                  │
│                  │                                   │
│                  └─ Rule: logs/ prefix               │
│                      Day 180: Delete                 │
└──────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **GRS** protects against regional outages for primary storage
- **Versioning** preserves overwritten blobs for 30 days before cleanup
- **Change feed** enables downstream event processing on object mutations

## Security Controls
- TLS 1.2 enforced; public blob access disabled
- GRS replication provides data durability

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
