# Azure Static Web Apps (Hybrid Rendering)

## Summary
Azure Static Web Apps (Standard SKU) configured for hybrid rendering — combining static pre-rendered content with server-side rendered (SSR) API routes. Supports staging environments and custom domains.

## Source
[Azure Static Web Apps overview](https://learn.microsoft.com/en-us/azure/static-web-apps/overview)

## Category
web

## Status
✅ implemented

## Architecture Overview
A Static Web Apps instance in the Standard SKU is deployed. Standard tier enables hybrid rendering with SSR functions, linking to Azure Functions (either managed or bring-your-own), custom domain support, and private endpoints.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_static_web_app` | Standard-tier SWA for hybrid rendering |
| `azurerm_log_analytics_workspace` | Workspace for platform logs |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- Standard SKU required for SSR / hybrid features

## Usage
```bash
cd web/static-web-apps-hybrid
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Integrate with GitHub Actions via the API key output for CI/CD deployment
- Add `azurerm_static_web_app_custom_domain` for custom domain binding
- Enable private endpoints for internal traffic only
