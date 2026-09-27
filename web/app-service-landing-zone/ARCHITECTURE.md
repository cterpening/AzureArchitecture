# Architecture Decision Record — Azure App Service Landing Zone

## Status
Implemented

## Key Decisions

### AD-001: VNet Integration
VNet-integrated App Service sends outbound traffic through the VNet. Required for accessing private resources (DB, Key Vault via PE).

### AD-002: Managed Identity + Key Vault
No connection strings in app settings. Key Vault URI passed as env var; identity authenticates via DefaultAzureCredential.

### AD-003: HTTPS-Only
`https_only = true` enforces TLS. HTTP traffic is automatically redirected.

## References
- [App Service baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant)

---
*Made with IBM Bob — Azure Architecture Accelerator*
