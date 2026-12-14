# Azure CDN + Blob Static Site — Global Static Content Delivery

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Existing classic CDN profiles only.** New Microsoft classic CDN profiles and domains closed to onboarding on August 15, 2025. Use the original resource group, profile and endpoint names. The Terraform AVM instructions below cover importing an existing installation. [Microsoft CDN lifecycle](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-cdn-comparison)

## New deployments use Azure Front Door Standard

The new layout deploys a storage static website and caches the entire site at the edge. Both Terraform and Bicep are available in the [Front Door Standard starter](../azure-front-door-cdn/README.md).

Preview a fresh deployment from the repository root. Use an unused Terraform state or the dedicated Bicep group.

```bash
cd web/azure-front-door-cdn
terraform -chdir=terraform init
terraform -chdir=terraform workspace new afd-blob-website-dev
terraform -chdir=terraform plan -var='environment=dev' -var='origin_kind=blob-website'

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
terraform -chdir=terraform init
terraform -chdir=terraform fmt
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=tfplan
terraform -chdir=terraform apply tfplan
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

Use this variant only with an existing Microsoft classic CDN profile and its existing resource group and endpoint names. The module reads the deployed profile to preserve its origin timeout. Azure closed new classic profile and domain onboarding on August 15, 2025. Before applying, import the deployed profile ID at `module.cdn_cdn.azapi_resource.front_door_profile` and import or move the existing endpoint, storage and resource group bindings. Check the plan for replacements. [Microsoft CDN lifecycle](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-cdn-comparison)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/cdn-blob-static-site/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cdn/profile 0.20.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cdn/profile/0.20.0/avm/res/cdn/profile).

Use this variant only with an existing Microsoft classic CDN profile and its existing resource group and endpoint names. The module reads the deployed profile to preserve its origin timeout. Azure closed new classic profile and domain onboarding on August 15, 2025. [Microsoft CDN lifecycle](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-cdn-comparison)

## Adopting an existing storage website

The native Terraform starter now manages the index and error documents in `azurerm_storage_account_static_website.static`. For a website previously configured inline in the storage account, import the existing settings with the account’s ARM ID, then review the plan before applying. [AzureRM static website import](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/storage_account_static_website#import)

```shell
terraform -chdir=terraform import 'azurerm_storage_account_static_website.static' "/subscriptions/<subscription-id>/resourceGroups/<resource-group>/providers/Microsoft.Storage/storageAccounts/<account-name>"
```

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.03 | $168.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
