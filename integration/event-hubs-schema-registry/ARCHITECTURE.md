# Architecture — Pattern #97: Event Hubs Schema Registry

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-<project>-<suffix>                              │
│                                                                     │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  Event Hubs Namespace: evhns-<project>-<suffix>               │   │
│  │  Standard | 1 TU | SystemAssigned Identity                    │   │
│  │                                                               │   │
│  │  ┌────────────────────────────────────────────────────────┐   │   │
│  │  │  Schema Registry                                        │   │   │
│  │  │                                                         │   │   │
│  │  │  ┌──────────────────────┐  ┌──────────────────────┐    │   │   │
│  │  │  │  event-schemas       │  │  json-schemas        │    │   │   │
│  │  │  │  Type: Avro          │  │  Type: JSON          │    │   │   │
│  │  │  │  Compat: Forward     │  │  Compat: Backward    │    │   │   │
│  │  │  └──────────────────────┘  └──────────────────────┘    │   │   │
│  │  └────────────────────────────────────────────────────────┘   │   │
│  │                                                               │   │
│  │  ┌────────────────────────────────────────────────────────┐   │   │
│  │  │  Event Hub: events                                      │   │   │
│  │  │  Partitions: 4 | Retention: 1 day                       │   │   │
│  │  │                                                         │   │   │
│  │  │  ┌────────────────────┐   ┌───────────────────────┐    │   │   │
│  │  │  │  $Default CG        │   │  processor-consumer CG│    │   │   │
│  │  │  └────────────────────┘   └───────────┬───────────┘    │   │   │
│  │  └────────────────────────────────────────┼───────────────┘   │   │
│  └───────────────────────────────────────────┼───────────────────┘   │
│                                              │                       │
│                               Event Processor (consumer)             │
│                                                                     │
│  ┌──────────────────────────────┐                                   │
│  │  Log Analytics Workspace      │◄── Diagnostic Logs & Metrics     │
│  │  log-<project>-<suffix>       │    (ArchiveLogs, OperationalLogs, │
│  └──────────────────────────────┘     AllMetrics)                   │
└─────────────────────────────────────────────────────────────────────┘

Producers ──► Event Hub (events) ──► Schema validation via SDK ──► Consumer Groups
                    │
                    ▼
             Schema Registry
           (validate on produce/consume)
```

## Component Roles

### Event Hubs Namespace (Standard)
- Hosts both the event hub and the Schema Registry
- Standard tier required for Schema Registry feature
- System-assigned identity available for downstream RBAC assignments

### Schema Groups

| Group | Type | Compatibility | Use Case |
|---|---|---|---|
| `event-schemas` | Avro | Forward | Producers evolve schemas; old consumers still work |
| `json-schemas` | JSON | Backward | Consumers evolve; old producers still work |

**Schema Compatibility Matrix:**

```
Forward:   NewSchema ──► OldReader  ✓   (producer controls evolution)
Backward:  OldSchema ──► NewReader  ✓   (consumer controls evolution)
Full:      Both directions          ✓   (strictest, slowest evolution)
None:      No compatibility checks  ✓   (fastest iteration)
```

### Event Hub (`events`)
- **4 partitions**: enables parallel consumption by up to 4 consumers per consumer group
- **1-day retention**: sufficient for re-processing during transient failures; increase for replay scenarios
- Multiple consumer groups enable fan-out to independent downstream systems

### Consumer Groups
- `$Default` — reserved for ad-hoc exploration and tooling
- `processor-consumer` — dedicated group for the primary event processor to maintain independent checkpoint state

### Log Analytics
- `ArchiveLogs` — capture events archived to storage (if archiving enabled)
- `OperationalLogs` — namespace management operations (create/delete/modify resources)
- `AllMetrics` — throughput, request counts, throttling, quota utilisation

## Data Flow

```
Producer Application
        │
        │ 1. Fetch schema from Registry (or register new)
        ▼
Schema Registry (event-schemas / json-schemas)
        │
        │ 2. Serialise payload with schema ID header
        ▼
Event Hub: events (partition routing)
        │
        ├── $Default consumer group ──► Monitoring / Ad-hoc
        │
        └── processor-consumer ──► Stream Processor (ASA / Spark / Functions)
```

## Security Controls

| Control | Implementation |
|---|---|
| Identity | System-assigned MSI on namespace |
| Monitoring | ArchiveLogs + OperationalLogs + AllMetrics |
| Data classification | Internal (CAF tag) |
| Schema evolution | Compatibility enforced per group |

## Design Decisions

1. **Two schema groups** with different compatibility modes allow Avro (binary, compact) and JSON (human-readable, flexible) producers to coexist in the same namespace.
2. **4 partitions** on `events` is a balance between parallelism and partition management overhead; increase to 8 or 16 for high-throughput scenarios.
3. **Standard tier** is the minimum tier supporting Schema Registry. Premium tier adds dedicated capacity and private endpoints.
4. **Separate consumer group** for the processor prevents checkpoint interference with other consumers reading the same hub.
