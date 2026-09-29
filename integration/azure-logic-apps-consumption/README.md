# Azure Logic Apps Consumption

Pattern #214 — Azure Logic Apps Consumption plan workflow with system-assigned identity and Log Analytics.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_logic_app_workflow` | Consumption Logic App workflow |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
