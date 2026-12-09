# Architecture Notes — MLOps v2

Reference: https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/machine-learning-operations-v2

## MLOps v2 Phases

```
┌─────────────────────────────────────────────────────────────────┐
│                        Data Estate                              │
│  ADLS Gen2: raw-data / processed-data / models containers       │
└───────────────────────────┬─────────────────────────────────────┘
                            │
┌───────────────────────────▼─────────────────────────────────────┐
│                 Model Development (Inner Loop)                   │
│  AML Workspace → Compute Cluster (scale-to-zero)                │
│  Application Insights (experiment tracking)                     │
└───────────────────────────┬─────────────────────────────────────┘
                            │
┌───────────────────────────▼─────────────────────────────────────┐
│                 Model Deployment (Outer Loop)                    │
│  ACR (container images) → AML Endpoints / AKS / Functions       │
└───────────────────────────┬─────────────────────────────────────┘
                            │
┌───────────────────────────▼─────────────────────────────────────┐
│                       Observability                             │
│  Log Analytics ← Diagnostic Settings (AML, KV, Storage, ACR)   │
└─────────────────────────────────────────────────────────────────┘
```

## Security Design

### Identity
- `azurerm_machine_learning_workspace.main` — SystemAssigned identity
  - `Storage Blob Data Contributor` on the storage account
  - `AcrPull` on the container registry
  - `Key Vault Secrets User` on the key vault
- `azurerm_machine_learning_compute_cluster.main` — SystemAssigned identity
  - `Storage Blob Data Contributor` on the storage account
  - `AcrPull` on the container registry

### Key Vault
- RBAC authorization mode (`enable_rbac_authorization = true`) — no legacy access policies
- Purge protection enabled to prevent accidental permanent deletion
- Soft delete retention: 7 days

### Storage
- ADLS Gen2 (`is_hns_enabled = true`) for hierarchical namespace support
- Blob versioning enabled for data lineage
- TLS 1.2 minimum
- All containers set to `private` access

### Container Registry
- `admin_enabled = false` — managed identity authentication only

## Compute Cluster Naming Constraint

Azure ML allows 3–32 characters for AmlCompute cluster names. The starter’s `cc-{project_name}-{env}` format uses up to 21 characters with the documented staging environment. Compute instances have a separate 3–24 character limit. [Azure resource naming rules](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/resource-name-rules#microsoftmachinelearningservices)

## Observability

Log Analytics is unconditional (not gated by a feature flag). Diagnostic settings cover:

| Resource | Log Categories | Metrics |
|---|---|---|
| AML Workspace | `AmlComputeClusterEvent`, `AmlComputeJobEvent`, `AmlRunStatusChangedEvent` | `AllMetrics` |
| Key Vault | `AuditEvent` | `AllMetrics` |
| Storage (blob) | `StorageRead`, `StorageWrite`, `StorageDelete` | `Transaction` |
| ACR | `ContainerRegistryRepositoryEvents`, `ContainerRegistryLoginEvents` | `AllMetrics` |

## Cost Considerations

| Component | Cost Driver | Optimization |
|---|---|---|
| Compute Cluster | Node-hours when running | `min_node_count = 0` scales to zero; use `LowPriority` for non-critical jobs |
| Compute Instance | Running hours | Disable with `enable_compute_instance = false` in non-dev environments |
| ACR | SKU tier + storage | `Basic` for dev; upgrade to `Standard`/`Premium` for geo-replication |
| Storage | Data volume + transactions | LRS sufficient for dev; GRS for prod |
| Log Analytics | Data ingestion volume | Tune `log_retention_days` per environment |
