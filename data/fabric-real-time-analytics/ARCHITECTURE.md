# Architecture Notes — Real-time Analytics with Microsoft Fabric

## Design Decisions

### Microsoft Fabric vs Azure Synapse
Fabric is the next-generation analytics platform, unifying capabilities previously split across Synapse Analytics, Power BI, and Data Factory under a single SaaS offering. OneLake provides a single data lake for the entire organization, eliminating data silos.

### Event Hubs for Streaming Ingestion
Event Hubs is the standard Azure ingestion layer for high-throughput event streams. Fabric's Real-Time Intelligence can connect directly to Event Hubs as an event stream source, enabling sub-second latency analytics.

### ADLS Gen2 as OneLake Landing Zone
OneLake uses ADLS Gen2 semantics. The `onelake` filesystem container serves as the landing zone for raw streaming data before Fabric pipelines process it into Delta/Parquet format in lakehouses.

### F2 Fabric Capacity
F2 is the smallest Fabric SKU suitable for development and testing. Compute Units (CUs) are shared across all Fabric workloads (Spark, warehouse, pipelines, Real-Time Intelligence) within the capacity.

## Security Considerations

- Event Hubs Namespace uses SystemAssigned MSI — Fabric connections should use MSI-based authentication rather than connection strings
- Storage Account uses SystemAssigned MSI — role assignment (`Storage Blob Data Contributor`) needed for Fabric workspace identity
- All data classified as `Confidential` per CAF data classification guidance for streaming/analytics workloads

## Scalability

| Dimension | Dev | Production |
|-----------|-----|-----------|
| Fabric SKU | F2 | F64–F512 |
| Event Hubs Capacity | 2 TU | 10–40 TU |
| Partition Count | 4 | 32 |
| Storage Replication | LRS | GRS |

## Known Gaps (sandbox vs production)

1. No VNet integration — production should use Private Endpoints for Event Hubs and Storage
2. No Fabric workspace resource — Fabric workspaces are managed via the Fabric REST API or portal, not ARM/Terraform
3. No capacity scaling rules — production should configure Fabric capacity auto-pause/resume
4. F2 capacity has no SLA — production workloads require F64+

## References

- [Microsoft Fabric documentation](https://learn.microsoft.com/en-us/fabric/)
- [Real-Time Intelligence in Fabric](https://learn.microsoft.com/en-us/fabric/real-time-intelligence/)
- [OneLake overview](https://learn.microsoft.com/en-us/fabric/onelake/onelake-overview)
- [Fabric capacity SKUs](https://learn.microsoft.com/en-us/fabric/enterprise/licenses)
