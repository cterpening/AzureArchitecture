# Azure Cache for Redis

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Service availability.** Azure Cache for Redis is retiring. Creation of Basic, Standard and Premium caches is restricted to eligible existing customers. [Microsoft retirement timeline](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

The cache resource in this starter uses classic Azure Cache for Redis. New customers lost access to Basic, Standard and Premium creation on April 1, 2026. Eligible existing customers can continue during the retirement period through September 30, 2028. For new workloads, evaluate Azure Managed Redis and verify client, cluster, authentication and region compatibility. [Microsoft Redis lifecycle update](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

## Summary

Implements the [Azure Cache for Redis](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-overview) caching pattern — in-memory data store for session state, query result caching, and pub/sub messaging, with an App Service consumer, Key Vault for connection string storage, and optional geo-replication and RDB backup for Premium SKU.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/best-practices/caching>
- **Article Title**: Caching guidance on Azure

## Category

`data`

## Status

✅ implemented

## Architecture Overview

- **Azure Cache for Redis** (Standard C1 by default) — in-memory key/value store with TLS 1.2, SSL-only port
- **App Service (Linux/Node 24)** — consumer application with Redis connection string in app settings
- **Key Vault** — stores Redis primary connection string as a secret
- **Application Insights + Log Analytics** — telemetry and Redis connected-client diagnostics
- **Premium SKU** — optional zone-redundant deployment with RDB backup and geo-replication

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| Redis Cache | `redis-<project>-<env>-<suffix>` | Standard C1, TLS only |
| App Service Plan | `asp-<project>-<env>-<suffix>` | Linux B2 |
| Web App | `app-<project>-<env>-<suffix>` | Node 24 LTS |
| Application Insights | `appi-<project>-<env>-<suffix>` | |
| Key Vault | `kv-<project>-<suffix>` | Standard, RBAC auth |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Terraform ≥ 1.0, Azure CLI ≥ 2.50
- `Microsoft.Cache`, `Microsoft.Web`, `Microsoft.KeyVault` providers registered

## Usage — Terraform

```bash
cd data/azure-cache-redis/terraform
terraform init
terraform plan -var="project_name=myredis" -var="environment=dev"
terraform apply -var="project_name=myredis" -var="environment=dev"
```

## Usage — Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-myredis-dev --location eastus
az deployment group create \
  --resource-group rg-myredis-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=myredis environment=dev
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `redis_sku` | `Standard` | `Basic`, `Standard`, or `Premium` |
| `redis_capacity` | `1` | Cache size (C1 = 1 GB) |
| `redis_family` | `C` | `C` for Basic/Standard, `P` for Premium |
| `enable_geo_replication` | `false` | Enable geo-replication (Premium only) |

## Security Considerations

- Non-SSL port disabled; TLS 1.2 minimum enforced
- Redis connection string stored in Key Vault, not in app config directly
- App Service managed identity assigned `Key Vault Secrets User`
- `maxmemory-policy: allkeys-lru` prevents OOM by evicting least-recently-used keys

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.13 | $125.56 | $1,506.72 |
| Including example usage | $4.58 | $139.39 | $1,672.68 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Standard C1: ~$55/month
- Premium P1: ~$380/month (zone-redundant, supports geo-replication + backup)
- Basic C0 (dev): ~$16/month

## Known Gaps

- Private endpoint for Redis not configured — add `azurerm_private_endpoint` for VNet-connected scenarios
- Redis Cluster mode (sharding) not configured — available in Premium C3+
- Azure Managed Redis is the generally available successor service. [Microsoft lifecycle and release notes](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

## Runtime upgrade

Set `ARM_SUBSCRIPTION_ID` or configure an explicit subscription ID for AzureRM 4. Review the plan and test deployed code and dependencies on Node.js 24 before switching traffic.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cache-redis 0.5.0](https://registry.terraform.io/modules/Azure/avm-res-cache-redis/azurerm/0.5.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

This starter uses the retiring Azure Cache for Redis service. Creation of Basic, Standard and Premium caches is restricted to eligible existing customers. [Microsoft retirement timeline](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/azure-cache-redis/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cache/redis 0.18.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cache/redis/0.18.1/avm/res/cache/redis). The module uses Redis 6, preserves access-key authentication and requests no availability zones. Premium uses one replica unless the original specifies another count.

This starter uses the retiring Azure Cache for Redis service. Creation of Basic, Standard and Premium caches is restricted to eligible existing customers. [Microsoft retirement timeline](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)
