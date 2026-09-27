# Architecture Decision Record — Azure API Management Developer Portal

## Status
Implemented

## Context

Organisations exposing APIs to internal developers, partners, or external consumers need a centralised API gateway that provides authentication, rate limiting, transformation, analytics, and a self-service developer portal. Azure API Management provides all these capabilities with CAF-compliant deployment patterns.

## Architecture Diagram

```
External Consumers          Internal Developers
        │                          │
        ▼ (HTTPS)                  ▼ (HTTPS)
┌──────────────────────────────────────────────────────────┐
│              Azure API Management                        │
│                                                          │
│  Gateway endpoint: apim-*.azure-api.net                  │
│  Developer portal: apim-*.developer.azure-api.net        │
│                                                          │
│  ┌────────────────────────────────────────────────────┐  │
│  │  Policies Pipeline (per-API or global)             │  │
│  │  1. Inbound: validate-jwt, rate-limit, CORS        │  │
│  │  2. Backend: set-backend-service, retry            │  │
│  │  3. Outbound: set-header, transform-response       │  │
│  │  4. On-Error: return-response                      │  │
│  └────────────────────┬───────────────────────────────┘  │
│                       │                                  │
└───────────────────────┼──────────────────────────────────┘
                        │
            ┌───────────▼───────────┐
            │  Backend APIs         │
            │  • Azure Functions    │
            │  • Container Apps     │
            │  • External endpoints │
            └───────────────────────┘

Supporting Infrastructure
┌────────────┐  ┌──────────────┐  ┌────────────────────────┐
│  Key Vault │  │  App Insights│  │  Log Analytics         │
│  TLS certs │  │  Req tracing │  │  Gateway + Audit logs  │
│  Named vals│  │              │  │                        │
└────────────┘  └──────────────┘  └────────────────────────┘
```

## Design Decisions

### AD-001: Developer SKU for Dev/Test

**Decision**: Default to `Developer` SKU for non-production environments.

**Rationale**: Developer SKU includes all Premium features (VNet, custom domains, multi-region) at ~2% of Premium cost. No SLA guarantees make it inappropriate for production, but it provides an exact functional match for testing policies, portal customisation, and API configuration.

**Consequences**: Zero SLA — a restart may cause 5–10 minutes of downtime. Switch to `Basic` or `Standard` for production.

### AD-002: User-Assigned Managed Identity

**Decision**: APIM uses a user-assigned managed identity to access Key Vault for TLS certificates and named values.

**Rationale**: APIM can reference Key Vault secrets as named values without storing credential values in the APIM configuration. Managed identity eliminates certificate rotation complexity.

**Consequences**: Key Vault must grant `Key Vault Secrets User` and `Key Vault Certificate User` to the identity. Certificate must exist in KV before APIM can reference it.

### AD-003: App Insights Logger Integration

**Decision**: Wire APIM to App Insights via the `azurerm_api_management_logger` resource.

**Rationale**: App Insights provides distributed tracing across the entire request chain (APIM → backend → downstream services). The `diagnostic` policy on each API controls sampling rate and what headers/body are logged.

**Consequences**: App Insights ingestion costs scale with traffic. Set `verbosity = "information"` and limit `body_bytes` to avoid excessive log volume.

### AD-004: Starter Product with Subscription Required

**Decision**: Pre-deploy a Starter product requiring a subscription key.

**Rationale**: Products gate API access. Subscription keys are the simplest consumer authentication mechanism. Developers self-register in the portal, request subscription approval, and receive a key.

**Consequences**: Subscription keys are bearer tokens — enforce JWT validation via policy for true authentication. Rotate keys periodically.

### AD-005: VNet Integration Optional

**Decision**: `virtual_network_type = "None"` by default; switchable to `External` or `Internal`.

**Rationale**: Public APIM is appropriate for external APIs. Internal mode isolates the gateway to a VNet, requiring Application Gateway or Azure Front Door in front for public access. This pattern supports both topologies via variable.

**Consequences**: `Internal` mode requires Premium SKU (significant cost increase). `External` mode exposes APIM with a public IP but can still access VNet-internal backends via VNet injection.

## Policy Examples

### Rate Limiting (global or per-product)

```xml
<policies>
  <inbound>
    <rate-limit calls="100" renewal-period="60" />
    <quota calls="10000" bandwidth="40000" renewal-period="3600" />
  </inbound>
</policies>
```

### JWT Validation (Entra ID)

```xml
<policies>
  <inbound>
    <validate-jwt header-name="Authorization" failed-validation-httpcode="401">
      <openid-config url="https://login.microsoftonline.com/{tenant-id}/v2.0/.well-known/openid-configuration" />
      <required-claims>
        <claim name="aud">
          <value>{api-app-id}</value>
        </claim>
      </required-claims>
    </validate-jwt>
  </inbound>
</policies>
```

## Operational Considerations

### Developer Portal

After deployment, publish the developer portal:

```bash
az apim portal publish \
  --resource-group rg-apimdev-dev \
  --name apim-apimdev-dev-<suffix>
```

### Monitoring Queries (KQL)

```kusto
// APIM gateway error rate
AzureDiagnostics
| where ResourceType == "SERVICE" and Category == "GatewayLogs"
| summarize ErrorRate = countif(responseCode_d >= 400) / count() * 100
  by bin(TimeGenerated, 5m)
| render timechart

// Top 10 slowest APIs
AzureDiagnostics
| where ResourceType == "SERVICE" and Category == "GatewayLogs"
| summarize avg(totalTime_d) by apiId_s
| top 10 by avg_totalTime_d desc
```

## References

- [Azure APIM documentation](https://learn.microsoft.com/en-us/azure/api-management/)
- [Developer portal overview](https://learn.microsoft.com/en-us/azure/api-management/api-management-howto-developer-portal)
- [APIM with App Gateway pattern](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/integration/app-gateway-internal-api-management-function)
- [APIM policy reference](https://learn.microsoft.com/en-us/azure/api-management/api-management-policies)
- [CAF for APIM](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/scenarios/app-platform/api-management/landing-zone-accelerator)

---
*Made with IBM Bob — Azure Architecture Accelerator*
