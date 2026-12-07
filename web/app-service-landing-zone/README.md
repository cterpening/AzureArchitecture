# Azure App Service Landing Zone

> **Source**: [Azure Architecture Center — App Service baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant)
> **Category**: Web
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

Deploys an **Azure App Service landing zone** — Linux App Service Plan (P1v3) with VNet integration, managed identity, Key Vault integration, Application Insights, and diagnostic logging.

## Scope and readiness

This is **partial coverage** of the linked Microsoft baseline. Both templates have App Service VNet integration for outbound traffic. Neither provisions Application Gateway with WAF, an App Service private endpoint for ingress, a private Azure SQL connection, or zone redundancy. Do not use this configuration as a private-only or zone-resilient deployment as written.

Both formats still default to Node.js 18, which is [end of life](https://nodejs.org/en/about/eol). Do not deploy the starter unchanged for a new workload. The Terraform starter pins AzureRM 3.x; [AzureRM 4.58 added Node.js 24 LTS support](https://github.com/hashicorp/terraform-provider-azurerm/releases/tag/v4.58.0). Refreshing both runtime defaults needs a separately tested provider upgrade. See [App Service Node.js configuration](https://learn.microsoft.com/en-us/azure/app-service/configure-language-nodejs).

## Resources Deployed

- App Service Plan (Linux, P1v3)
- Linux Web App (Node.js 18, VNet-integrated, HTTPS-only)
- VNet with app subnet delegated to Microsoft.Web/serverFarms
- Key Vault (RBAC, purge protection)
- Application Insights + Log Analytics
- User-assigned managed identity

## CAF Compliance

- **Naming**: `asp-`, `app-`, `kv-`, `log-`, `appi-`, `id-`, `vnet-`
- **Tagging**: 6 mandatory CAF tags
- **Network**: VNet integration, HTTPS-only
- **Monitoring**: Both formats provision Application Insights and Log Analytics. Terraform has App Service diagnostic settings; the Bicep template does not configure an equivalent setting.

## Offline checks

From this starter, use `terraform init -backend=false` and `terraform validate` for Terraform, or `bicep build bicep/main.bicep --no-restore` for Bicep. These commands do not deploy Azure resources. A compile or validation pass does not establish runtime support, reachability, or parity with the Microsoft baseline. The default P1v3 plan and monitoring can incur costs if deployed.

## References

- [App Service baseline](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant)
- [VNet integration](https://learn.microsoft.com/en-us/azure/app-service/overview-vnet-integration)

---
*Made with IBM Bob — Azure Architecture Accelerator*
