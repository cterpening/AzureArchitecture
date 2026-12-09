# Azure Static Web Apps with Blob Storage + CDN

Existing classic CDN deployments only. The default Microsoft CDN profile closed to new profiles and domain onboarding on August 15, 2025. For new deployments use Azure Front Door Standard or Premium. Inventory origins, routing rules, TLS certificates and custom domains before staging a replacement and moving DNS. [Microsoft comparison and migration guidance](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-cdn-comparison)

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

## Usage

### Terraform

```bash
cd web/static-web-apps-cdn
terraform init
terraform apply -var project_name=mysite -var environment=prod
```

### Get the SWA deployment token (for CI/CD)

```bash
terraform output -raw static_web_app_api_key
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
| `cdn_sku` | `Standard_Microsoft` | CDN provider SKU |

## Operational Considerations

- **CI/CD**: Static Web Apps natively integrates with GitHub Actions. Every PR gets a preview environment (`https://<branch>.<swa-domain>.azurestaticapps.net`).
- **SWA Functions API**: Attach an Azure Functions app to `/api` routes directly within the SWA — no CORS configuration needed.
- **CDN cache purge**: After uploading new media, purge the CDN endpoint: `az cdn endpoint purge --content-paths "/*"`.
- **Custom domains**: Add custom domains to both SWA and CDN endpoint; SWA provides free managed TLS certificate.
- **GRS storage**: Geo-redundant storage ensures media availability even if the primary region is unavailable.

## Cost Considerations

| Component | Cost |
|---|---|
| SWA Free | $0 (100 GB bandwidth/month) |
| SWA Standard | ~$9/month + bandwidth |
| Storage GRS | ~$0.023/GB/month |
| CDN Standard Microsoft | $0.0075–$0.081/GB depending on region |
| Log Analytics | Minimal (access logs per request) |

For high-traffic sites, CDN egress typically costs less than Storage direct egress.

## Security Considerations

- `DataClassification = "Public"` — static content is intentionally public.
- HTTPS-only enforced on CDN endpoint via delivery rule (HTTP → 301 redirect).
- `min_tls_version = "TLS1_2"` on Storage account.
- SWA Standard supports passwordless staging environment access control.
- Blob Storage CORS restricted to GET/HEAD/OPTIONS methods.

## Next Steps

1. Add a custom domain to the SWA and CDN endpoint.
2. Wire the SWA API backend to Azure Functions for serverless APIs.
3. Enable CDN compression (gzip/brotli) for text assets.
4. Set up Azure Front Door Premium as a global WAF + CDN replacement for enterprise-scale scenarios.
