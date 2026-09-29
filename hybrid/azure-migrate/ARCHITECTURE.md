# Architecture — Azure Migrate

## Pattern
Centralized migration hub for assessing and migrating on-premises workloads to Azure.

## Components

```
┌────────────────────────────────────────────────────────┐
│                  Azure Migrate Project                 │
│                                                        │
│  Discovery & Assessment ──▶ Log Analytics Workspace   │
│  Migration Tools ──────────▶ Azure Site Recovery       │
│  Database Migration ───────▶ Azure Database Migration  │
│  Web App Migration ────────▶ App Service Migration     │
└────────────────────────────────────────────────────────┘
```

## Key Design Decisions

1. **Migrate Project** aggregates all migration waves
2. **Log Analytics** stores dependency analysis and performance data
3. **Storage Account** holds discovered VM data from the appliance
4. **Appliance** (on-premises) connects to project — not deployed by IaC

## Migration Waves

1. Discover & assess (Azure Migrate appliance on-premises)
2. Right-size recommendations
3. Replicate (Azure Site Recovery)
4. Test failover
5. Cutover

## Security

- TLS 1.2 minimum on storage
- Log Analytics data encrypted at rest
- Migrate project uses Azure RBAC for access control
