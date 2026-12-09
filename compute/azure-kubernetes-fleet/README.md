# Azure Kubernetes Fleet Manager

Pattern #230 — Azure Kubernetes Fleet Manager for multi-cluster management and workload orchestration.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_kubernetes_fleet_manager` | AKS Fleet Manager hub |
| `azurerm_log_analytics_workspace` | Monitoring workspace |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.ContainerService/fleets.

**Terraform.** The original deploys Microsoft.ContainerService/fleets. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload. The published AKS cluster resource and single-cluster AKS patterns do not model a Fleet Manager or fleet membership.
