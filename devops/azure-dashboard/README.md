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
