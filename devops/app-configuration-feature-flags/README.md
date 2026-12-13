# Azure App Configuration with Feature Flags

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Centralised runtime configuration management using **Azure App Configuration** with Key Vault secret references, label-based environment separation, and **feature flags** for controlled feature rollout. Applications read configuration and feature state at runtime without redeployment — enabling dynamic configuration, A/B testing, and gradual rollout via SDK polling.

## Source Reference

- [Azure App Configuration overview](https://learn.microsoft.com/en-us/azure/azure-app-configuration/overview)
- [Feature management overview](https://learn.microsoft.com/en-us/azure/azure-app-configuration/concept-feature-management)
- [Use Key Vault references in App Configuration](https://learn.microsoft.com/en-us/azure/azure-app-configuration/use-key-vault-references-dotnet-core)

## Category

`devops`

## Status

✅ Implemented

## Architecture Overview

```
┌───────────────────────────────────────────────┐
│           App Configuration (Standard)         │
│                                                │
│  Key-Values (label: dev / staging / prod)      │
│  ├── api:baseUrl       → "https://..."         │
│  ├── api:maxRetryCount → "3"                   │
│  └── db:password       ─────────────────────┐  │
│                                             │  │
│  Feature Flags (label: env)                 │  │
│  ├── BetaUI   (disabled)                    │  │
│  └── DarkMode (enabled)                     │  │
└─────────────────────────────────────────────┼──┘
         │ Key Vault reference                │
         │ resolved at runtime                ▼
         │                        ┌──────────────────┐
         │                        │    Key Vault      │
         │                        │  db-password      │
         │                        └──────────────────┘
         │ User-Assigned MSI: Key Vault Secrets User
         │
         ▼ SDK polling (push / pull)
┌──────────────┐  ┌──────────────┐  ┌──────────────┐
│  App Service │  │  AKS Pod     │  │  Function App│
│  (dev label) │  │ (prod label) │  │ (staging)    │
└──────────────┘  └──────────────┘  └──────────────┘
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | Audit and HTTP request logs |
| `azurerm_user_assigned_identity` | MSI for App Config → Key Vault secret references |
| `azurerm_key_vault` | Stores secrets referenced from App Config |
| `azurerm_key_vault_secret` (example) | Placeholder `db-password` secret |
| `azurerm_app_configuration` (Standard) | Config store with local auth disabled, purge protection |
| `azurerm_app_configuration_key` (×3) | `api:baseUrl`, `api:maxRetryCount`, KV reference for `db:password` |
| `azurerm_app_configuration_feature` (×2) | `BetaUI` (off), `DarkMode` (on) |
| `azurerm_role_assignment` (×3) | KV Administrator (deployer), KV Secrets User (MSI), App Config Data Owner (deployer) |
| `azurerm_monitor_diagnostic_setting` | Audit + HttpRequest logs → Log Analytics |

## Prerequisites

- Azure subscription with Contributor access
- Terraform ≥ 1.0
- Azure CLI with Bicep extension
- `Microsoft.AppConfiguration` RP registered

## Usage

### Terraform

```hcl
# terraform.tfvars
project_name = "myapp"
environment  = "dev"
location     = "eastus"
sku          = "standard"
```

```bash
cd devops/app-configuration-feature-flags/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-myapp-dev --location eastus
az deployment group create \
  --resource-group rg-myapp-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp environment=dev
```

### Reading config from .NET

```csharp
builder.Configuration.AddAzureAppConfiguration(options =>
{
    options.Connect(new Uri("<endpoint>"), new DefaultAzureCredential())
           .Select("*", LabelFilter.Null)
           .Select("*", "dev")        // environment-specific overrides
           .ConfigureKeyVault(kv =>
           {
               kv.SetCredential(new DefaultAzureCredential());
           })
           .UseFeatureFlags(ff =>
           {
               ff.Label = "dev";
               ff.CacheExpirationInterval = TimeSpan.FromSeconds(30);
           });
});
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `project_name` | *(required)* | Alphanumeric, max 12 chars |
| `environment` | `dev` | Label applied to all seeded keys |
| `location` | `eastus` | Azure region |
| `sku` | `standard` | `free` (10 replicas limit) or `standard` |
| `log_retention_days` | `30` | Log Analytics retention days |

## Operational Considerations

- **Labels**: Each key-value is tagged with `var.environment`. Apps in different environments read only their own label — same store, isolated config.
- **Local auth disabled**: `local_auth_enabled = false` forces all access through Azure AD (RBAC). Connection strings are unavailable.
- **Polling vs push**: The Azure SDK polls for changes by default (configurable interval). For near-instant propagation, use the App Configuration change notification event (Event Grid) to trigger a config refresh.
- **Geo-replication** (Standard only): Add replicas in additional regions for multi-region apps via the Portal or `az appconfig replica create`.
- **Purge protection**: Enabled on Standard SKU — deleted store is soft-deleted for 7 days.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.20 | $36.50 | $438.00 |
| Including example usage | $1.65 | $50.33 | $603.96 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- **Free tier**: 1 store per subscription, 10 KB storage, 1,000 requests/day — suitable for dev/test.
- **Standard tier**: ~$1.20/day per store, 4 replicas included, 200 KB storage, unlimited requests.
- Feature flags and KV references count as regular key-value operations.

## Security Considerations

- Local auth disabled — no connection string exists; all access requires Azure AD token.
- Key Vault references mean secret values are never stored in App Config — only a pointer URI.
- User-assigned MSI with `Key Vault Secrets User` scope-limited to the single Key Vault.
- Audit logs capture all read/write operations on the configuration store.

## Next Steps

1. Assign `App Configuration Data Reader` to application identities (AKS workload identity, App Service MSI).
2. Add percentage-based rollout filter to `BetaUI` feature flag for gradual rollout.
3. Wire App Configuration change events to Azure Event Grid for real-time push refresh.
4. Add additional labels (`staging`, `prod`) with environment-specific values.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-appconfiguration-configurationstore 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-appconfiguration-configurationstore/azure/0.6.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/app-configuration-feature-flags/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/app-configuration/configuration-store 0.10.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/app-configuration/configuration-store/0.10.2/avm/res/app-configuration/configuration-store). Free stores have zero soft-delete retention. Standard stores use the original seven days.
