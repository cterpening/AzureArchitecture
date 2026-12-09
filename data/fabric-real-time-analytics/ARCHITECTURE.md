# Architecture Notes — Real-time Analytics with Microsoft Fabric

## Design Decisions

### Microsoft Fabric vs Azure Synapse
Fabric is the next-generation analytics platform, unifying capabilities previously split across Synapse Analytics, Power BI, and Data Factory under a single SaaS offering. OneLake provides a single data lake for the entire organization, eliminating data silos.

### Event Hubs for Streaming Ingestion
Event Hubs is the standard Azure ingestion layer for high-throughput event streams. Fabric's Eventstream can connect to the hub by using a Fabric workspace identity. Measure end-to-end freshness under the expected load.

### ADLS Gen2 landing account
Terraform creates the `onelake` filesystem in a separate Azure storage account. Fabric OneLake is managed by Fabric. The [media workflow](MEDIA_OBSERVABILITY.md) streams directly from Event Hubs into Eventhouse.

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
2. Assign a Fabric workspace to capacity and select its authorized identity before rendering the media items.
3. No capacity scaling rules — production should configure Fabric capacity auto-pause/resume
4. Validate capacity, latency, throughput and workspace licensing against the production workload.

## References

- [Microsoft Fabric documentation](https://learn.microsoft.com/en-us/fabric/)
- [Real-Time Intelligence in Fabric](https://learn.microsoft.com/en-us/fabric/real-time-intelligence/)
- [OneLake overview](https://learn.microsoft.com/en-us/fabric/onelake/onelake-overview)
- [Fabric capacity SKUs](https://learn.microsoft.com/en-us/fabric/enterprise/licenses)
