# Azure Static Web Apps + API

Pattern #211 — Azure Static Web Apps (Standard SKU) with Application Insights for full-stack JAMstack apps.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_static_web_app` | Static Web App (Standard) |
| `azurerm_application_insights` | Application Insights |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
