# Architecture Decision Record — Azure Site Recovery

## Status
Accepted

## Context
Production workloads require cross-region disaster recovery with defined RTO/RPO SLAs. Azure Site Recovery provides VM-level replication and orchestrated failover without requiring a secondary data center.

## Decision
Deploy Azure Site Recovery using the Azure-to-Azure (A2A) replication scenario. The Recovery Services Vault is hosted in the secondary region.

## Key Design Decisions

### 1. Vault in Secondary Region
The vault resides in the recovery region so it remains accessible when the primary region fails.

### 2. Replication Policy
- **Recovery Point Retention**: 24 hours (1440 minutes) — allows point-in-time failover
- **App-Consistent Snapshots**: every 60 minutes — ensures application state consistency

### 3. Network Mapping
Source VNet is mapped to recovery VNet so replicated VMs retain network topology during failover.

### 4. Managed Identity
All diagnostic data flows through Log Analytics in the secondary region.

## Consequences
- **Positive**: Automated failover orchestration, near-zero RPO/RTO capability
- **Positive**: No agent required for Azure VM replication (agentless A2A)
- **Negative**: Replication incurs egress charges and storage costs in secondary region
- **Trade-off**: 24h RPO window — reduce to 4h for stricter SLA workloads

## References
- [Azure Site Recovery overview](https://learn.microsoft.com/azure/site-recovery/site-recovery-overview)
- [Azure-to-Azure replication architecture](https://learn.microsoft.com/azure/site-recovery/azure-to-azure-architecture)
