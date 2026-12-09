# Architecture Notes: Azure Static Web Apps with Blob + CDN

## New deployments use Azure Front Door Standard

The new layout serves the application from Static Web Apps and its public `/media/*` files through Front Door. Both Terraform and Bicep are available in the [Front Door Standard starter](../azure-front-door-cdn/README.md).

## Existing Microsoft classic CDN deployments

The Terraform and Bicep files in this directory manage existing Azure CDN Standard from Microsoft (classic) profiles. Microsoft closed new profile creation and domain onboarding on August 15, 2025 and retires this service September 30, 2027. Keep the deployed resource addresses and classic state during migration. [Microsoft migration procedure](https://learn.microsoft.com/en-us/azure/cdn/migrate-tier)

## Design Decisions

### Static Web Apps vs App Service for SPAs

| Option | Pros | Cons |
|---|---|---|
| App Service | Full control, any framework | VM cost, manual TLS, no preview envs |
| **Static Web Apps** | Free/Standard tier, built-in CI/CD, preview envs, managed cert | Framework-limited SSR support, no VNet in Free |
| Blob static website | Cheapest, pure static | No serverless API, no CI/CD integration |

For modern SPA/SSG workloads, SWA provides the best developer experience. For SSR (Next.js, Nuxt) or complex backend APIs, App Service or Container Apps may be better.

### Two-Layer Storage Strategy

```
Static Web Apps ($web container — managed by SWA CLI/CI)
  → Framework-built HTML/CSS/JS bundles
  → Deployed automatically via GitHub Actions

Blob Storage (media container — managed separately)
  → Images, videos, PDFs, large binaries
  → CDN-cached for edge delivery
  → Uploaded separately (CLI, AZCopy, application backend)
```

This separation allows:
- Framework builds to be fast (small JS bundles only)
- Media assets to be cached at CDN edge without rebuilding the app

### CDN Delivery Rule: HTTPS Enforcement

```
Rule order: 1
Condition: RequestScheme == HTTP
Action:    UrlRedirect(PermanentRedirect, Https)
```

All HTTP requests to the CDN endpoint are permanently redirected to HTTPS. Combined with `isHttpAllowed = false` on the endpoint, HTTP is fully blocked at the CDN layer.

### GRS vs LRS for Storage

`Standard_GRS` (Geo-Redundant Storage) is selected because:
- Media assets are write-once, read-many — no consistency concerns with async geo-replication
- If primary region fails, the CDN endpoint can be manually re-pointed to the secondary read endpoint (`storageaccount-secondary.blob.core.windows.net`)
- Cost difference is minimal for typical media asset sizes

For disaster recovery, change CDN origin host to the secondary endpoint:
```bash
az cdn endpoint update \
  --origin-host-name <storage-secondary>.blob.core.windows.net
```

### Static Web App: Standard SKU

Standard SKU is used because:
- Brings private endpoint support (VNet integration for backend API traffic)
- Allows custom authentication providers (AAD, Auth0)
- Staging environments with access control (not public)
- SLA: 99.95%

Free SKU is suitable for personal/hobby projects but lacks SLA and VNet features.

### DataClassification: Public

Static web app content and media assets are intentionally `Public` — they are served to anonymous internet users. Backend APIs connected to SWA should have their own resource group with `DataClassification = Internal` or higher.

## CI/CD Integration

```
Developer push to main branch
  → GitHub Actions workflow triggers
  → SWA CLI builds framework (React/Next/Angular/Vue)
  → Uploads to SWA hosting environment
  → Preview URL available at PR comment

Manual media upload
  → AZCopy or az storage blob upload-batch
  → CDN purge triggered by CI step:
     az cdn endpoint purge --content-paths "/media/*"
```

## Cache Strategy

| Asset type | CDN cache behaviour | TTL recommendation |
|---|---|---|
| HTML | No cache (SWA serves directly) | N/A |
| JS/CSS bundles | Cache (immutable if hash in filename) | 1 year |
| Images (media/) | Cache | 7 days |
| Videos | Cache | 30 days |

Set cache-control headers on Blob upload:
```bash
az storage blob update \
  --container-name media \
  --name image.jpg \
  --content-cache-control "public, max-age=604800"
```

## Security Hardening Checklist

- [ ] Restrict CORS `allowed_origins` from `*` to specific production domain
- [ ] Enable SWA authentication (built-in AAD or custom OIDC) for internal tools
- [ ] Add Azure Front Door Premium + WAF policy for DDoS and bot protection at scale
- [ ] Disable direct Storage static website endpoint access — force all requests through CDN
- [ ] Enable Azure Policy to enforce HTTPS-only on CDN endpoints across subscriptions

## References

- [SWA supported frameworks](https://learn.microsoft.com/en-us/azure/static-web-apps/front-end-frameworks)
- [SWA API integration](https://learn.microsoft.com/en-us/azure/static-web-apps/add-api)
- [Azure CDN delivery rules](https://learn.microsoft.com/en-us/azure/cdn/cdn-rules-engine-reference)
- [Static website hosting](https://learn.microsoft.com/en-us/azure/storage/blobs/storage-blob-static-website)
- [CDN vs Front Door](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-cdn-comparison)
