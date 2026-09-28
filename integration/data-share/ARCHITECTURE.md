# Architecture — Pattern #96: Azure Data Share

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-<project>-<suffix>                              │
│                                                                     │
│  ┌──────────────────────────────┐    ┌──────────────────────────┐   │
│  │  Storage Account              │    │  Data Share Account       │   │
│  │  st<project><suffix>          │    │  dsa-<project>-<suffix>   │   │
│  │  Standard LRS | TLS 1.2       │    │  Identity: SystemAssigned │   │
│  │                               │    └────────────┬─────────────┘   │
│  │  ┌───────────────────────┐    │                 │                  │
│  │  │  Container: shared-data│◄───┼─── Blob Data   │                  │
│  │  │  (private)            │    │    Reader role  │                  │
│  │  └───────────────────────┘    │                 │                  │
│  └──────────────────────────────┘    ┌─────────────▼─────────────┐   │
│                                      │  Data Share                │   │
│                                      │  <project>-share           │   │
│                                      │  Kind: CopyBased           │   │
│                                      │  Schedule: Daily @06:00UTC │   │
│                                      │  Terms: NDA                │   │
│                                      └───────────┬───────────────┘   │
│                                                  │                   │
│                                            Invitation                │
│                                                  │                   │
│                                                  ▼                   │
│                                       External / Internal            │
│                                       Data Consumer                  │
│                                                                     │
│  ┌──────────────────────────────┐                                   │
│  │  Log Analytics Workspace      │◄── Diagnostic Logs & Metrics     │
│  │  log-<project>-<suffix>       │    (ShareSubscriptionOperations,  │
│  └──────────────────────────────┘     ShareOperations, AllMetrics)   │
└─────────────────────────────────────────────────────────────────────┘
```

## Component Roles

### Data Share Account
- Management plane for all Data Shares within this account
- System-assigned managed identity used for RBAC access to source storage
- Supports multiple shares, each with independent schedules and datasets

### Data Share (CopyBased)
- **Kind: CopyBased** — data is physically copied to consumer storage at each snapshot trigger
- **Snapshot schedule**: Daily at 06:00 UTC — configurable by modifying `start_time` and `recurrence`
- **Terms**: NDA agreement text embedded in the share definition for legal traceability
- Alternative `kind = "InPlace"` shares data in-place (ADLSv2 only) without copying

### Storage Account + Container
- Standard LRS backing store for datasets to be shared
- `shared-data` container holds structured or unstructured datasets
- MSI (Data Share Account identity) granted `Storage Blob Data Reader` — least-privilege

### Role Assignment
- **Storage Blob Data Reader** (built-in role ID `2a2b9908-...`) on the storage account scope
- Principle of least privilege: read-only access, cannot modify or delete blobs

### Log Analytics
- `ShareSubscriptionOperations` — tracks when consumers accept, terminate, or trigger snapshots
- `ShareOperations` — tracks share creation, modification, deletion
- `AllMetrics` — baseline platform metrics

## Data Flow

```
Dataset Upload
      │
      ▼
Storage Account (shared-data container)
      │
      │ Daily snapshot trigger (06:00 UTC)
      ▼
Data Share (CopyBased snapshot)
      │
      │ Copy operation (MSI reads source blobs)
      ▼
Consumer Storage Account (consumer-managed)
      │
      ▼
Consumer Analytics Workload
```

## Security Controls

| Control | Implementation |
|---|---|
| Identity | System-assigned MSI for Data Share account |
| Storage access | RBAC — Storage Blob Data Reader only |
| Encryption in transit | TLS 1.2 minimum |
| Public blob access | Disabled |
| Audit logging | ShareOperations + ShareSubscriptionOperations |

## Design Decisions

1. **CopyBased** sharing chosen for broad storage account compatibility — InPlace requires Azure Data Lake Storage Gen2 with hierarchical namespace.
2. **Daily snapshot** at 06:00 UTC avoids peak hours; modify `recurrence = "Hour"` for near-real-time sharing.
3. **Role assignment at storage account scope** (not subscription) follows least-privilege principle.
4. **`formatdate("YYYY-MM-DD", timestamp())`** provides today's date for the snapshot start — pin to a fixed future date in production pipelines to avoid state drift.
