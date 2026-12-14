# Azure Static Web Apps with Blob Storage + CDN

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## New deployments use Azure Front Door Standard

The new layout serves the application from Static Web Apps and its public `/media/*` files through Front Door. Both Terraform and Bicep are available in the [Front Door Standard starter](../azure-front-door-cdn/README.md).

Preview a fresh deployment from the repository root. Use an unused Terraform state or the dedicated Bicep group.

```bash
cd web/azure-front-door-cdn
terraform -chdir=terraform init
terraform -chdir=terraform workspace new afd-static-web-app-media-dev
terraform -chdir=terraform plan -var='environment=dev' -var='origin_kind=static-web-app-media'

# Bicep alternative
az group create --name rg-afd-static-web-app-media-dev --location eastus2
az deployment group what-if --resource-group rg-afd-static-web-app-media-dev --template-file bicep/main.bicep \
  --parameters environment=dev originKind=static-web-app-media
```

To stage the modern endpoint alongside an existing classic deployment, use a fresh state or a dedicated group, select `static-web-app-media`, and supply the assets account's blob service hostname (`primaryEndpoints.blob`). The original deployment retains ownership of its resources. [Deploy, publish and test content](../azure-front-door-cdn/README.md#publish-and-verify) · [Stage a classic origin and plan cutover](../azure-front-door-cdn/README.md#stage-an-existing-classic-origin)

## Existing Microsoft classic CDN deployments

The Terraform and Bicep files in this directory manage existing Azure CDN Standard from Microsoft (classic) profiles. Microsoft closed new profile creation and domain onboarding on August 15, 2025 and retires this service September 30, 2027. Keep the deployed resource addresses and classic state during migration. [Microsoft migration procedure](https://learn.microsoft.com/en-us/azure/cdn/migrate-tier)

## Overview

Global delivery of static web applications using **Azure Static Web Apps** (managed hosting for React, Angular, Vue, Next.js, Blazor WASM) combined with **Azure Blob Storage** static website hosting for large media assets and a **CDN endpoint** for edge caching and HTTPS enforcement. Together they provide a zero-server-management, globally distributed frontend with sub-100ms asset delivery worldwide.

## Source Reference

- [Azure Static Web Apps overview](https://learn.microsoft.com/en-us/azure/static-web-apps/overview)
- [Static website hosting in Blob Storage](https://learn.microsoft.com/en-us/azure/storage/blobs/storage-blob-static-website)
- [Azure CDN overview](https://learn.microsoft.com/en-us/azure/cdn/cdn-overview)

## Category

`web`

## Status

✅ Implemented

## Architecture Overview

```
                    Browser
                       │
          ┌────────────┴────────────┐
          ▼                         ▼
  Azure Static Web Apps          Azure CDN Endpoint
  swa-{name}.azurestaticapps.net  cdn-assets-{name}.azureedge.net
  (SPA / SSG / SSR hosting)       (cached media assets)
  • Built-in CI/CD (GitHub Actions)   │
  • Preview environments per PR   ┌───┘
  • Integrated serverless API     ▼
    (Azure Functions)         Blob Storage origin
                              st{name}.blob.core.windows.net
                              • $web container (static website)
                              • media container (images, video)
                              • GRS replication
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | CDN access logs + storage metrics |
| `azurerm_storage_account` (GRS) | Static website + media assets origin |
| `azurerm_storage_container` (media) | Public blob container for media assets |
| `azurerm_static_web_app` (Standard) | Managed SPA/SSG/SSR hosting |
| `azurerm_cdn_profile` | CDN profile (Standard Microsoft) |
| `azurerm_cdn_endpoint` | CDN endpoint over Blob origin with HTTPS enforce rule |
| `azurerm_monitor_diagnostic_setting` (CDN) | AzureCdnAccessLog → Log Analytics |
| `azurerm_monitor_diagnostic_setting` (Storage) | StorageRead/Write → Log Analytics |

## Prerequisites

- Azure subscription with Contributor access
- Terraform ≥ 1.0
- Azure CLI with Bicep extension
- GitHub/GitLab/Bitbucket repository for SWA CI/CD integration

## Existing classic installation

### Terraform

```bash
cd web/static-web-apps-cdn
terraform -chdir=terraform init
terraform -chdir=terraform apply -var project_name=mysite -var environment=prod
```

### Get the SWA deployment token (for CI/CD)

```bash
terraform -chdir=terraform output -raw static_web_app_api_key
```

Set this as `AZURE_STATIC_WEB_APPS_API_TOKEN` in your GitHub Actions secrets.

### GitHub Actions workflow (example)

```yaml
- uses: Azure/static-web-apps-deploy@v1
  with:
    azure_static_web_apps_api_token: ${{ secrets.AZURE_STATIC_WEB_APPS_API_TOKEN }}
    repo_token: ${{ secrets.GITHUB_TOKEN }}
    action: upload
    app_location: "/"
    output_location: "dist"
```

### Upload media to CDN origin

```bash
az storage blob upload-batch \
  --source ./media \
  --destination media \
  --account-name <storage-name> \
  --auth-mode login
```

Access via CDN: `https://<cdn-endpoint>.azureedge.net/media/image.jpg`

## Customization

| Variable | Default | Description |
|---|---|---|
| `project_name` | *(required)* | Alphanumeric, max 12 chars |
| `environment` | `dev` | dev / staging / prod |
| `location` | `eastus` | Storage + CDN resource region |
| `static_web_app_location` | `eastus2` | SWA supported regions |
| `swa_sku_tier` | `Standard` | `Free` or `Standard` |
| `cdn_sku` | `Standard_Microsoft` | Existing Microsoft classic profile only |

## Operational Considerations

- **CI/CD**: Static Web Apps natively integrates with GitHub Actions. Every PR gets a preview environment (`https://<branch>.<swa-domain>.azurestaticapps.net`).
- **SWA Functions API**: Attach an Azure Functions app to `/api` routes directly within the SWA — no CORS configuration needed.
- **CDN cache purge**: After uploading new media, purge the CDN endpoint: `az cdn endpoint purge --content-paths "/*"`.
- Existing classic CDN domains need a certificate and migration inventory. New CDN domains belong on the modern profile. Static Web Apps manages its app hostname separately.
- **GRS storage**: Geo-redundant storage ensures media availability even if the primary region is unavailable.

## Cost considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.30 | $9.00 | $108.00 |
| Including example usage | $0.76 | $23.27 | $279.22 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


Include the existing classic CDN, GRS storage, Static Web Apps tier and log ingestion in the estimate. During parallel validation, budget for Front Door Standard's profile fee, requests and data transfer. [Front Door pricing](https://azure.microsoft.com/en-us/pricing/details/frontdoor/)

## Security Considerations

- `DataClassification = "Public"` — static content is intentionally public.
- HTTPS-only enforced on CDN endpoint via delivery rule (HTTP → 301 redirect).
- `min_tls_version = "TLS1_2"` on Storage account.
- SWA Standard supports passwordless staging environment access control.
- Blob Storage CORS restricted to GET/HEAD/OPTIONS methods.

## Next Steps

1. Inventory the current app and CDN domains and certificates for migration.
2. Wire the SWA API backend to Azure Functions for serverless APIs.
3. Enable CDN compression (gzip/brotli) for text assets.
4. Validate the staged Front Door hostname before any custom-domain cutover.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-web-staticsite 0.7.0](https://registry.terraform.io/modules/Azure/avm-res-web-staticsite/azurerm/0.7.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/static-web-apps-cdn/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/static-site 0.9.6](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/static-site/0.9.6/avm/res/web/static-site).

## Adopting an existing storage website

The native Terraform starter now manages the index and error documents in `azurerm_storage_account_static_website.assets`. For a website previously configured inline in the storage account, import the existing settings with the account’s ARM ID, then review the plan before applying. [AzureRM static website import](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/storage_account_static_website#import)

```shell
terraform -chdir=terraform import 'azurerm_storage_account_static_website.assets' "/subscriptions/<subscription-id>/resourceGroups/<resource-group>/providers/Microsoft.Storage/storageAccounts/<account-name>"
```
