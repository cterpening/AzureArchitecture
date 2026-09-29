# Azure Monitor Logs

Pattern #220 — Centralized Log Analytics Workspace with Container Insights and VM Insights solutions.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_log_analytics_workspace` | 90-day PerGB2018 workspace |
| `azurerm_log_analytics_solution` (ContainerInsights) | AKS monitoring |
| `azurerm_log_analytics_solution` (VMInsights) | VM performance maps |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
