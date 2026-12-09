# Architecture Decision Record — Azure CDN + Blob Static Site

Existing classic CDN deployments only. The default Microsoft CDN profile closed to new profiles and domain onboarding on August 15, 2025. For new deployments use Azure Front Door Standard or Premium. Inventory origins, routing rules, TLS certificates and custom domains before staging a replacement and moving DNS. [Microsoft comparison and migration guidance](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-cdn-comparison)

## Status
Accepted

## Context
Static web content (SPAs, documentation, media) does not require server-side compute. Serving directly from a CDN-backed blob storage endpoint reduces cost, eliminates server management, and provides global PoP distribution.

## Decision
Use Azure Blob Storage static website hosting as the origin, fronted by Azure CDN Standard_Microsoft. An HTTP-to-HTTPS delivery rule enforces TLS for all visitors.

## Key Design Decisions

### 1. Standard_Microsoft CDN SKU
Standard_Microsoft provides HTTPS, custom domains, delivery rules, and geo-filtering without requiring Verizon/Akamai premium SKUs. It is the recommended starting point for most static sites.

### 2. HTTP-to-HTTPS Delivery Rule
The `EnforceHTTPS` delivery rule (order 1) issues a `302 Found` redirect for all HTTP requests. This is enforced at the CDN edge before the request reaches the origin.

### 3. Static Website Origin (not Blob endpoint)
The CDN origin uses `primary_web_host` (the static website endpoint, e.g., `storageaccount.z13.web.core.windows.net`) rather than the blob service endpoint. This ensures `index.html` is served for root requests and custom 404 handling works.

### 4. allowBlobPublicAccess: true
Static website hosting requires the storage account to allow public blob access for the `$web` container. The storage account itself is not open — only content explicitly uploaded to `$web` is served publicly.

## Consequences
- **Positive**: Near-zero infrastructure cost for static sites
- **Positive**: Global CDN distribution with no infrastructure management
- **Negative**: No server-side rendering — purely static content
- **Trade-off**: Standard_Microsoft CDN lacks advanced WAF — use Azure Front Door if WAF is required

## References
- [Static website hosting in Azure Storage](https://learn.microsoft.com/azure/storage/blobs/storage-blob-static-website)
- [Integrate Azure CDN with Azure Storage](https://learn.microsoft.com/azure/cdn/cdn-create-a-storage-account-with-cdn)
- [CDN delivery rules](https://learn.microsoft.com/azure/cdn/cdn-rules-engine)
