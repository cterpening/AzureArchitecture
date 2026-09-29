# Azure Managed Grafana

Pattern #225 — Azure Managed Grafana (Standard SKU) with Azure Monitor Workspace integration.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_dashboard_grafana` | Managed Grafana (Standard, API key enabled) |
| `azurerm_monitor_workspace` | Azure Monitor Prometheus workspace |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
