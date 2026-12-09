# Azure Front Door Standard delivery

A global Front Door Standard endpoint redirects HTTP to HTTPS. A single origin group forwards to the public DNS hostname of the chosen origin. The backend request uses that hostname as the Host header and validates the origin's TLS certificate.

| Deployment | Backend | Edge path |
|---|---|---|
| Blob static website | Storage website endpoint with index and error documents | `/*` |
| Static Web App with public media | Blob service endpoint with anonymous read access on the media container. The app is served directly from its Static Web Apps hostname. | `/media/*` |
| Existing public HTTPS origin | Explicit caller-provided hostname | `/*` |

Either storage layout can reuse an origin managed by an existing deployment. Its original storage, app, and CDN can continue serving during parallel validation. [Deployment, caching and migration](README.md)
