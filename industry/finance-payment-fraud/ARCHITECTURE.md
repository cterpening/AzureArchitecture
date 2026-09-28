# Architecture — Pattern #99: Finance Payment Fraud Detection

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-<project>-<suffix>                              │
│                                                                     │
│  Payment Sources (POS, Mobile, Web)                                 │
│          │                                                          │
│          ▼ (AMQP/HTTPS)                                             │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  Event Hubs Namespace: evhns-<project>-<suffix>               │   │
│  │  Standard | 2 TU | SystemAssigned Identity                    │   │
│  │                                                               │   │
│  │  ┌──────────────────────────────────────────────────────┐    │   │
│  │  │  Event Hub: payment-transactions                       │    │   │
│  │  │  8 Partitions | 1-day retention                        │    │   │
│  │  └──────────────────────────────────────────────────────┘    │   │
│  └──────────────────────────────────────────────────────────────┘   │
│          │                                                          │
│          ▼ (Event Hub input)                                        │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  Stream Analytics Job: asa-<project>-<suffix>                 │   │
│  │  Compatibility: 1.2 | SU: 6 | SystemAssigned Identity         │   │
│  │                                                               │   │
│  │  SELECT AccountId, COUNT(*), SUM(Amount)                      │   │
│  │  FROM payment-input TIMESTAMP BY TransactionTime              │   │
│  │  GROUP BY AccountId, TumblingWindow(minute, 5)                │   │
│  │  HAVING COUNT(*) > 5 OR SUM(Amount) > 10000                   │   │
│  └──────────────────────────────────────────────────────────────┘   │
│          │                                                          │
│          ▼ (Blob output)                                            │
│  ┌──────────────────────────┐   ┌──────────────────────────────┐   │
│  │  Storage Account          │   │  Key Vault                    │   │
│  │  st<project><suffix>      │   │  kv-<project>-<suffix>        │   │
│  │  Standard LRS | TLS 1.2   │   │  Standard | Purge Protected   │   │
│  │                           │   │  RBAC Authorization           │   │
│  │  fraud-alerts (container) │   │  90-day soft delete           │   │
│  └──────────────────────────┘   └──────────────────────────────┘   │
│                                                                     │
│  ┌──────────────────────────────┐                                   │
│  │  Log Analytics Workspace      │◄── Execution, Authoring,        │
│  │  log-<project>-<suffix>       │    AllMetrics                   │
│  └──────────────────────────────┘                                   │
└─────────────────────────────────────────────────────────────────────┘
```

## Component Roles

### Event Hubs (Standard, 2 TU)
- **8 partitions**: High-throughput ingestion supporting up to 8 parallel consumers
- **2 throughput units**: 2 MB/s ingress, 4 MB/s egress — sized for moderate payment volumes
- Scale to Standard with auto-inflate for variable payment traffic spikes

### Stream Analytics Job (6 SU)
- **Velocity check**: Tumbling window of 5 minutes groups transactions by `AccountId`
- **Thresholds**: >5 transactions OR >$10,000 total triggers fraud flag
- **`events_out_of_order_policy = "Adjust"`**: Handles late-arriving events from distributed POS systems
- **`output_error_policy = "Drop"`**: Prevents pipeline stall on malformed output records
- **6 SU**: Balances parallelism and cost — 1 SU per 2 partitions is typical

### Storage Account + Container
- `fraud-alerts` container receives JSON output from Stream Analytics
- Standard LRS: cost-optimised for append-heavy fraud alert workloads
- Downstream: Azure Functions or Logic Apps can react to new blobs for alerting

### Key Vault
- **Purge protection**: Prevents accidental or malicious key deletion — critical for financial compliance
- **90-day soft delete**: Exceeds PCI-DSS recommended retention minimum
- **RBAC authorization**: Modern role-based model replacing legacy vault access policies

## Detection Logic

```
TumblingWindow(5 min)
        │
        ▼
┌─────────────────────────────────┐
│  Per AccountId aggregation:      │
│  - COUNT(*) of transactions      │
│  - SUM(Amount)                   │
└───────────────┬─────────────────┘
                │
    ┌───────────┴──────────┐
    │                      │
COUNT > 5             SUM > $10,000
    │                      │
    └───────────┬──────────┘
                │
          FRAUD ALERT ──► fraud-alerts container
```

## Security Controls

| Control | Implementation |
|---|---|
| Data classification | Confidential (CAF tag — financial data) |
| Key management | Key Vault with purge protection + RBAC |
| Storage security | Private access, TLS 1.2 minimum |
| Identity | System-assigned MSI on Event Hubs + ASA |
| Audit logging | Execution + Authoring + AllMetrics |

## Scaling Guidance

| Volume | Recommended Configuration |
|---|---|
| < 1K TPS | 2 TU, 6 SU, 8 partitions (default) |
| 1K–5K TPS | 4 TU, 12 SU, 16 partitions |
| 5K–20K TPS | 8 TU, 24 SU, 32 partitions |
| > 20K TPS | Premium Event Hubs + dedicated cluster |

## Design Decisions

1. **Tumbling window** chosen over sliding/hopping because fraud velocity checks need non-overlapping periods to avoid double-counting.
2. **`compatibility_level = "1.2"`**: Latest ASA compatibility level supporting improved JSON handling and UDFs.
3. **Key Vault with RBAC** rather than access policies: easier to audit, aligns with Azure AD Conditional Access, no per-principal vault policy limits.
4. **`output_error_policy = "Drop"`**: In fraud detection, it is better to drop malformed records than to halt the pipeline and miss legitimate fraud alerts.
