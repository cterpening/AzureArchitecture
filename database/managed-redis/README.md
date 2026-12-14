# Pattern #95 — Classic Azure Cache for Redis

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Service availability.** This starter uses the retiring Azure Cache for Redis service. Creation of Basic, Standard and Premium caches is restricted to eligible existing customers. [Microsoft retirement timeline](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

The cache resource in this starter uses classic Azure Cache for Redis. New customers lost access to Basic, Standard and Premium creation on April 1, 2026. Eligible existing customers can continue during the retirement period through September 30, 2028. For new workloads, evaluate Azure Managed Redis and verify client, cluster, authentication and region compatibility. [Microsoft Redis lifecycle update](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

Both templates configure Redis 6 on classic Premium. Microsoft lists 6.0 as the available classic Premium version. For a migration to Azure Managed Redis, validate the target tier, DNS, client authentication and cutover separately. [Redis versions by tier](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-how-to-upgrade)

For a deployable App Service workload that caches PostgreSQL reads and invalidates keys after commit, see [Cache-aside with Azure Managed Redis and PostgreSQL](../cache-aside-redis-postgresql/).

## Overview

Deploys a **Premium Azure Cache for Redis** with private network access, system-assigned managed identity, and full observability via Log Analytics. The cache is isolated behind a private endpoint, with no public network access, meeting enterprise security and compliance requirements.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Logical container |
| Log Analytics Workspace | `log-<project>-<suffix>` | Centralised monitoring |
| Virtual Network | `vnet-<project>-<suffix>` | Network isolation |
| Subnet | `snet-redis` | Private endpoint host |
| Azure Cache for Redis | `redis-<project>-<suffix>` | Premium Redis cache |
| Private Endpoint | `pe-redis-<project>-<suffix>` | Private connectivity |
| Diagnostic Setting | `diag-redis-<suffix>` | Log/metric forwarding |

## Prerequisites

- Azure subscription with Contributor access
- Terraform >= 1.3 or Azure CLI / Bicep toolchain
- Resource provider `Microsoft.Cache` registered

## Usage — Terraform

```hcl
module "managed_redis" {
  source       = "./database/managed-redis/terraform"
  project_name = "myapp"
  environment  = "prod"
  location     = "eastus"
  capacity     = 1
  owner        = "platform-team"
  cost_center  = "CC-1234"
}
```

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=myapp" -var="owner=platform-team" -var="cost_center=CC-1234"
terraform -chdir=terraform apply
```

## Usage — Bicep

```bash
az group create --name rg-myapp-prod --location eastus
az deployment group create \
  --resource-group rg-myapp-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp owner=platform-team costCenter=CC-1234
```

## Variables

| Name | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name (max 14, lowercase alphanumeric) |
| `environment` | string | `dev` | Environment (dev/staging/prod) |
| `location` | string | `eastus` | Azure region |
| `capacity` | number | `1` | Redis Premium cache capacity units |
| `vnet_cidr` | string | `10.0.0.0/16` | VNet address space |
| `redis_subnet_cidr` | string | `10.0.1.0/24` | Subnet CIDR for private endpoint |
| `log_retention_days` | number | `30` | Log Analytics retention (days) |
| `owner` | string | — | Owner tag value |
| `cost_center` | string | — | Cost centre tag value |
| `tags` | map(string) | `{}` | Additional tags |

## Outputs

| Name | Description |
|---|---|
| `resource_group_name` | Resource group name |
| `redis_hostname` | Redis cache hostname |
| `redis_ssl_port` | Redis SSL port number |
| `log_analytics_workspace_id` | Log Analytics workspace resource ID |

## Security Notes

- Public network access is **disabled**; all connectivity is via private endpoint.
- Non-SSL port is **disabled**; TLS 1.2 minimum is enforced.
- System-assigned managed identity is enabled for future Key Vault integration.
- Data Classification tag is set to **Confidential**.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $13.56 | $412.45 | $4,949.40 |
| Including example usage | $14.01 | $426.27 | $5,115.24 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


The Premium P1 SKU (capacity=1) is approximately **$0.554/hour** in East US. Adjust `capacity` for throughput needs. Private endpoints incur additional hourly charges (~$0.01/hour per endpoint).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cache-redis 0.5.0](https://registry.terraform.io/modules/Azure/avm-res-cache-redis/azurerm/0.5.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

This starter uses the retiring Azure Cache for Redis service. Creation of Basic, Standard and Premium caches is restricted to eligible existing customers. [Microsoft retirement timeline](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/managed-redis/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cache/redis 0.18.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cache/redis/0.18.1/avm/res/cache/redis). The module uses Redis 6, preserves access-key authentication and requests no availability zones. Premium uses one replica unless the original specifies another count.

This starter uses the retiring Azure Cache for Redis service. Creation of Basic, Standard and Premium caches is restricted to eligible existing customers. [Microsoft retirement timeline](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)
