# Azure Dashboard

Pattern #221 — Azure Portal Dashboard for centralized operational visibility.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_dashboard` | Portal dashboard tile |
| `azurerm_log_analytics_workspace` | Backend log source |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform diagnostics

The Portal dashboard uses Microsoft.Portal/dashboards. Azure Monitor lists dashboard resource logs under Microsoft.Dashboard/dashboards, a different resource type. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)
