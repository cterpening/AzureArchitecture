# Azure Tags Governance

Pattern #224 — Azure Policy to auto-inherit Resource Group tags onto child resources.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_policy_definition` | Tag inheritance modify policy |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform diagnostics

The tag policy assignment has no resource-scoped log category in the Azure Monitor index. The existing optional workspace and identity are available for integration. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)
