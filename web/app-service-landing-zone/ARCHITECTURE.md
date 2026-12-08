# Architecture Decision Record — Azure App Service Landing Zone

## Status
Implemented

## Key Decisions

### AD-001: VNet Integration
The Linux app uses a subnet delegated to App Service for outbound VNet integration. Private ingress, private endpoints and route-all configuration are outside this starter.

### AD-002: Managed Identity + Key Vault
Both templates expose the vault URI and the user-assigned identity's client ID to application code. Terraform grants the identity Key Vault Secrets User and sets the Application Insights connection string when monitoring is enabled. Bicep configures the vault for RBAC and leaves the identity's permissions to the operator.

### AD-003: HTTPS-Only
`https_only = true` enforces TLS. HTTP traffic is automatically redirected.

## References
- [App Service baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant)

---
*Made with IBM Bob — Azure Architecture Accelerator*
