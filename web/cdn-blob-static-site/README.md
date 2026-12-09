# Azure CDN + Blob Static Site — Global Static Content Delivery

Existing classic CDN deployments only. The default Microsoft CDN profile closed to new profiles and domain onboarding on August 15, 2025. For new deployments use Azure Front Door Standard or Premium. Inventory origins, routing rules, TLS certificates and custom domains before staging a replacement and moving DNS. [Microsoft comparison and migration guidance](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-cdn-comparison)

## Overview
Azure CDN with Blob Storage static website hosting provides a globally distributed, low-cost delivery platform for single-page applications, documentation sites, and media content. This pattern enforces HTTPS, deploys a CDN delivery rule for HTTP-to-HTTPS redirect, and wires Log Analytics diagnostics.

## Architecture

```
Browser
  │ HTTPS
  ▼
Azure CDN Endpoint (cdne-cdn-static-<env>)
  │  Standard_Microsoft SKU
  │  HTTP→HTTPS delivery rule
  │
  ▼
Azure Blob Storage Static Website
  (st<prefix>)
  ├── $web container
  │   ├── index.html
  │   └── 404.html
  │
  └── Static content served via primary_web_endpoint

Log Analytics Workspace
(CDN diagnostic logs)
```

## Components

| Resource | Purpose |
|---|---|
| Storage Account | Static website hosting ($web container) |
| CDN Profile (Standard_Microsoft) | CDN tier with built-in HTTPS, delivery rules |
| CDN Endpoint | Global PoP distribution, HTTP redirect rule |
| Log Analytics Workspace | CDN access and performance diagnostics |

## CAF Naming
- Storage: `stcdnstatic<env>` (truncated to 24 chars)
- CDN Profile: `cdnp-cdn-static-<env>`
- CDN Endpoint: `cdne-cdn-static-<env>`
- Log Analytics: `law-cdn-static-<env>`

## Deployment

### Terraform
```bash
cd web/cdn-blob-static-site
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep
```bash
az deployment group create \
  --resource-group rg-cdn-static-prod \
  --template-file bicep/main.bicep \
  --parameters environment=prod
```

## Post-Deploy: Upload Static Content
```bash
az storage blob upload-batch \
  --source ./dist \
  --destination '$web' \
  --account-name <storage-account-name> \
  --overwrite
```

## Tags Applied
| Tag | Value |
|---|---|
| Environment | prod |
| Workload | cdn-static-site |
| ManagedBy | Terraform / Bicep |
| Owner | platform-team@example.com |
| CostCenter | CC-WEB-001 |
| DataClassification | Public |

## Terraform monitoring upgrade

Terraform exports account transaction metrics and enables read, write and delete logs on the storage service endpoints used by this starter. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)
