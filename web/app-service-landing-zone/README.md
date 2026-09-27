# Azure App Service Landing Zone

> **Source**: [Azure Architecture Center — App Service baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant)
> **Category**: Web
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

Deploys an **Azure App Service landing zone** — Linux App Service Plan (P1v3) with VNet integration, managed identity, Key Vault integration, Application Insights, and diagnostic logging.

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
- **Monitoring**: AppServiceHTTPLogs + AppServiceConsoleLogs

## Deployment

```bash
cd web/app-service-landing-zone
terraform init && terraform apply
```

## References

- [App Service baseline](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant)
- [VNet integration](https://learn.microsoft.com/en-us/azure/app-service/overview-vnet-integration)

---
*Made with IBM Bob — Azure Architecture Accelerator*
