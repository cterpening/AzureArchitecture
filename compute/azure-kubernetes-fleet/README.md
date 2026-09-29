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
