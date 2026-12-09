# Azure CDN + Blob Static Site — Global Static Content Delivery

## New deployments use Azure Front Door Standard

The new layout deploys a storage static website and caches the entire site at the edge. Both Terraform and Bicep are available in the [Front Door Standard starter](../azure-front-door-cdn/README.md).

Preview a fresh deployment from the repository root. Use an unused Terraform state or the dedicated Bicep group.

```bash
cd web/azure-front-door-cdn
terraform init
terraform workspace new afd-blob-website-dev
terraform plan -var='environment=dev' -var='origin_kind=blob-website'

# Bicep alternative
az group create --name rg-afd-blob-website-dev --location eastus2
az deployment group what-if --resource-group rg-afd-blob-website-dev --template-file bicep/main.bicep \
  --parameters environment=dev originKind=blob-website
```

To stage the modern endpoint alongside an existing classic deployment, use a fresh state or a dedicated group, select `blob-website`, and supply the existing storage website hostname (`primaryEndpoints.web`). The original deployment retains ownership of its resources. [Deploy, publish and test content](../azure-front-door-cdn/README.md#publish-and-verify) · [Stage a classic origin and plan cutover](../azure-front-door-cdn/README.md#stage-an-existing-classic-origin)

## Existing Microsoft classic CDN deployments

The Terraform and Bicep files in this directory manage existing Azure CDN Standard from Microsoft (classic) profiles. Microsoft closed new profile creation and domain onboarding on August 15, 2025 and retires this service September 30, 2027. Keep the deployed resource addresses and classic state during migration. [Microsoft migration procedure](https://learn.microsoft.com/en-us/azure/cdn/migrate-tier)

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

## Existing classic deployment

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

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cdn-profile 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-cdn-profile/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
