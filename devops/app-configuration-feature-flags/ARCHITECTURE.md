# Architecture Notes: Azure App Configuration with Feature Flags

## Design Decisions

### Standard SKU

Standard is selected as the default because:
- `local_auth_enabled = false` (RBAC-only) is supported on both tiers but Standard allows geo-replication
- Purge protection (soft-delete, 7-day retention) is only available on Standard
- Production workloads need the 99.9% SLA that Standard provides

### Label Strategy

All seeded key-values carry the deployment environment as their label. Applications specify `Select("*", environment)` — this means the same store serves dev, staging, and prod without cross-contamination.

```
key              label=dev    label=staging   label=prod
api:baseUrl      dev-url      staging-url     prod-url
api:maxRetryCount   3             3              5
db:password      kv-ref       kv-ref          kv-ref (different KV secret)
```

### Key Vault References

Sensitive values (passwords, connection strings, API keys) are stored in Key Vault and only a **pointer URI** is placed in App Config. At runtime the SDK resolves the reference using the application's managed identity — the secret value never enters App Config storage or logs.

```
App Config store
  db:password → {"uri":"https://kv.../secrets/db-password"}

SDK resolve path:
  App → App Config (reads pointer) → Key Vault (reads secret value)
  Both hops use DefaultAzureCredential (MSI in production)
```

### Identity Architecture

```
User-Assigned MSI (id-{projectName}-appconfig-{suffix})
  └── Key Vault Secrets User → Key Vault
         ↑ assigned to App Config store (for KV reference resolution)

Application MSI (e.g., App Service system identity)
  └── App Configuration Data Reader → App Config store
```

### Feature Flag Schema

Feature flags are stored as key-values with:
- Key: `.appconfig.featureflag/{flagName}`
- Content-Type: `application/vnd.microsoft.appconfig.ff+json;charset=utf-8`
- Value: JSON with `id`, `description`, `enabled`, and optional `conditions` (filters)

The Terraform resource `azurerm_app_configuration_feature` abstracts this schema. In Bicep, the raw key-value representation is used since no dedicated `featureFlag` resource type exists.

### Percentage Rollout Pattern

To enable `BetaUI` for 10% of users, update the feature flag value:

```json
{
  "id": "BetaUI",
  "enabled": true,
  "conditions": {
    "client_filters": [
      {
        "name": "Microsoft.Percentage",
        "parameters": { "Value": 10 }
      }
    ]
  }
}
```

### Real-Time Config Push

Default SDK polling is every 30 seconds. For near-instant propagation:
1. Enable App Configuration change event → Event Grid
2. Subscribe with an Azure Function or webhook
3. Call `IConfigurationRefresher.TryRefreshAsync()` on notification

## Observability

- `Audit` logs: all CRUD operations on key-values and feature flags (who, when, what)
- `HttpRequest` logs: all SDK read operations with latency and status
- Both stream to Log Analytics for KQL queries and alert rules

## Security Hardening Checklist

- [ ] Disable public network access and add private endpoint (`publicNetworkAccess = 'Disabled'`)
- [ ] Grant `App Configuration Data Reader` (not Owner) to application identities
- [ ] Enable Azure AD Conditional Access policies for interactive access
- [ ] Rotate Key Vault secrets referenced from App Config on a schedule
- [ ] Set up Azure Monitor alert for failed read operations (config unavailability)

## References

- [App Configuration best practices](https://learn.microsoft.com/en-us/azure/azure-app-configuration/howto-best-practices)
- [Feature management .NET SDK](https://learn.microsoft.com/en-us/azure/azure-app-configuration/feature-management-dotnet-reference)
- [Dynamic configuration using polling](https://learn.microsoft.com/en-us/azure/azure-app-configuration/enable-dynamic-configuration-aspnet-core)
- [Key Vault references](https://learn.microsoft.com/en-us/azure/azure-app-configuration/use-key-vault-references-dotnet-core)
