# Azure Container Storage

Pattern #237 — Deploy an AKS cluster with Azure Container Storage extension (NVMe/SCSI-based persistent volumes for stateful workloads).

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_kubernetes_cluster` | AKS cluster (Standard_L8s_v3 — NVMe local disks) |
| ARM template deployment | Azure Container Storage Kubernetes extension |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | container-storage |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- `Standard_L8s_v3` provides local NVMe disks required by Azure Container Storage
- Azure Container Storage extension (`microsoft.azurecontainerstorage`) not available as a direct azurerm 3.x resource — ARM template used
- Supports storage pools: Ephemeral NVMe, Azure Disks, and Azure Elastic SAN
- Creates Kubernetes `StorageClass` objects for PVC provisioning
