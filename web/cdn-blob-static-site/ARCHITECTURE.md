# Architecture Decision Record — Azure CDN + Blob Static Site

## New deployments use Azure Front Door Standard

The new layout deploys a storage static website and caches the entire site at the edge. Both Terraform and Bicep are available in the [Front Door Standard starter](../azure-front-door-cdn/README.md).

## Existing Microsoft classic CDN deployments

The Terraform and Bicep files in this directory manage existing Azure CDN Standard from Microsoft (classic) profiles. Microsoft closed new profile creation and domain onboarding on August 15, 2025 and retires this service September 30, 2027. Keep the deployed resource addresses and classic state during migration. [Microsoft migration procedure](https://learn.microsoft.com/en-us/azure/cdn/migrate-tier)

## Status
Accepted

## Context
Static web content (SPAs, documentation, media) does not require server-side compute. Serving directly from a CDN-backed blob storage endpoint reduces cost, eliminates server management, and provides global PoP distribution.

## Decision
Use Azure Blob Storage static website hosting as the origin, fronted by Azure CDN Standard_Microsoft. An HTTP-to-HTTPS delivery rule enforces TLS for all visitors.

## Key Design Decisions

### 1. Standard_Microsoft CDN SKU
The deployed Microsoft classic SKU provides HTTPS, delivery rules and geo-filtering. Use the linked Front Door Standard layout for a new website.

### 2. HTTP-to-HTTPS Delivery Rule
The `EnforceHTTPS` delivery rule (order 1) issues a `302 Found` redirect for all HTTP requests. This is enforced at the CDN edge before the request reaches the origin.

### 3. Static Website Origin (not Blob endpoint)
The CDN origin uses `primary_web_host` (the static website endpoint, e.g., `storageaccount.z13.web.core.windows.net`) rather than the blob service endpoint. This ensures `index.html` is served for root requests and custom 404 handling works.

### 4. allowBlobPublicAccess: true
The classic starter allows anonymous blob access at the account level. The Azure Storage website endpoint serves public site content independently of that setting. [Microsoft static website hosting](https://learn.microsoft.com/en-us/azure/storage/blobs/storage-blob-static-website)

## Consequences
- **Positive**: Near-zero infrastructure cost for static sites
- **Positive**: Global CDN distribution with no infrastructure management
- **Negative**: No server-side rendering — purely static content
- **Trade-off**: Standard_Microsoft CDN lacks advanced WAF — use Azure Front Door if WAF is required

## References
- [Static website hosting in Azure Storage](https://learn.microsoft.com/azure/storage/blobs/storage-blob-static-website)
- [Integrate Azure CDN with Azure Storage](https://learn.microsoft.com/azure/cdn/cdn-create-a-storage-account-with-cdn)
- [CDN delivery rules](https://learn.microsoft.com/azure/cdn/cdn-rules-engine)
