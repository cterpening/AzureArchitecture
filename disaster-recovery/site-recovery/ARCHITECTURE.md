# Architecture — Azure Site Recovery

## Pattern
Multi-region VM replication with automated failover for business continuity.

## Flow

```
Primary Region (eastus2)         DR Region (westus2)
  Recovery Services Vault ──────▶ Recovery Services Vault
  VM Replication (continuous)
  RPO: ~1 minute
  RTO: ~15 minutes (test failover)
```

## Key Design Decisions

1. Two vaults (one per region) — replication runs between them
2. System-assigned identity on each vault
3. Replication policy: RPO 1h, app-consistent 4h, retention 24h
