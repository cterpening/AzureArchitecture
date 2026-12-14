# Azure Database for PostgreSQL Flexible Server

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Fully managed **PostgreSQL Flexible Server** with VNet integration (private subnet delegation), Azure AD authentication, high-availability (optional zone-redundant standby), configurable backup, and automatic maintenance windows. The admin password is generated at deploy time and stored in Key Vault — no plaintext secrets in code or state.

For a deployable App Service workload that caches PostgreSQL reads and invalidates keys after commit, see [Cache-aside with Azure Managed Redis and PostgreSQL](../cache-aside-redis-postgresql/).

## Source Reference

- [Azure Database for PostgreSQL Flexible Server overview](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/overview)
- [Networking in Flexible Server](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/concepts-networking)
- [High availability in Flexible Server](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/concepts-high-availability)

## Category

`database`

## Status

✅ Implemented

## Architecture Overview

```
┌─────────────────────────────────────────────────┐
│  Virtual Network  10.0.0.0/16                   │
│                                                  │
│  snet-pg  10.0.1.0/24                           │
│  (delegated: Microsoft.DBforPostgreSQL/          │
│   flexibleServers)                               │
│                                                  │
│  ┌──────────────────────────────────────────┐   │
│  │  PostgreSQL Flexible Server (zone 1)     │   │
│  │  Primary ──── Zone-Redundant HA ────────► Zone 2 standby (optional)
│  │  • PostgreSQL 16                         │   │
│  │  • Azure AD + password auth              │   │
│  │  • TLS 1.2 min, log_connections on       │   │
│  │  • Backup 7d, maintenance Sun 02:00      │   │
│  │  • appdb database                        │   │
│  └──────────────────────────────────────────┘   │
└─────────────────────────────────────────────────┘
         │ private DNS resolution
         ▼
{name}.private.postgres.database.azure.com
         │ password stored in Key Vault
         ▼
     Key Vault  (pg-admin-password secret)
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | PostgreSQL logs and metrics |
| `azurerm_key_vault` + secret | Stores generated admin password |
| `azurerm_virtual_network` | VNet for private server access |
| `azurerm_subnet` (delegated) | PostgreSQL delegation subnet |
| `azurerm_private_dns_zone` | Private DNS zone for FQDN resolution |
| `azurerm_private_dns_zone_virtual_network_link` | Links DNS zone to VNet |
| `azurerm_postgresql_flexible_server` | Managed PostgreSQL instance |
| `azurerm_postgresql_flexible_server_configuration` (×4) | TLS 1.2, log_connections, log_disconnections, log_duration |
| `azurerm_postgresql_flexible_server_database` | Application database (`appdb`) |
| `azurerm_monitor_diagnostic_setting` | PostgreSQL logs + AllMetrics |

## Prerequisites

- Azure subscription with Contributor access
- Terraform ≥ 1.3.0 with AzureRM 5.16.0
- Azure CLI with Bicep extension
- `Microsoft.DBforPostgreSQL` RP registered

## Usage

### Terraform

```hcl
# terraform.tfvars
project_name          = "myapp"
environment           = "prod"
location              = "eastus"
pg_sku_name           = "GP_Standard_D4s_v3"
pg_storage_mb         = 65536
ha_mode               = "ZoneRedundant"
geo_redundant_backup  = true
backup_retention_days = 35
```

```bash
cd database/postgresql-flexible-server/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-myapp-prod --location eastus
az deployment group create \
  --resource-group rg-myapp-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp environment=prod \
               pgAdminPassword="$(az keyvault secret show ...)" \
               haMode=ZoneRedundant geoRedundantBackup=true
```

### Connection string (application)

```
postgresql://pgadmin@psql-myapp-prod-<suffix>.postgres.database.azure.com:5432/appdb?sslmode=require
```

Password retrieved from Key Vault at app startup (use Secrets Store CSI Driver or App Service Key Vault reference).

## Customization

| Variable | Default | Description |
|---|---|---|
| `project_name` | *(required)* | Alphanumeric, max 12 chars |
| `environment` | `dev` | dev / staging / prod |
| `pg_version` | `16` | PostgreSQL major version (14/15/16) |
| `pg_sku_name` | `B_Standard_B1ms` | Burstable (dev), GP (prod) |
| `pg_storage_mb` | `32768` | 32 GB — increase in 1 GB increments |
| `ha_mode` | `Disabled` | `ZoneRedundant` for production |
| `geo_redundant_backup` | `false` | Enable for cross-region backup |
| `backup_retention_days` | `7` | 7–35 days |

## Operational Considerations

- Set the database storage allocation with `pg_storage_mb`. The native starter leaves the automatic growth setting at its provider default.
- **HA failover**: Zone-redundant HA provides ~60 second RTO (automatic failover). SameZone HA provides faster failover but no zone protection.
- **Read replicas**: Not provisioned in this baseline — add `azurerm_postgresql_flexible_server_virtual_endpoint` (preview) or use Azure portal for read replica creation.
- **Maintenance window**: Set to Sunday 02:00 UTC to minimise business-hours impact.
- **Azure AD authentication**: Enabled alongside password auth. Assign `postgres` database role to Azure AD groups for passwordless application access.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.55 | $16.59 | $199.08 |
| Including example usage | $1.00 | $30.46 | $365.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


| SKU | vCores | RAM | Est. monthly |
|---|---|---|---|
| `B_Standard_B1ms` (dev) | 1 burstable | 2 GB | ~$14 |
| `GP_Standard_D4s_v3` (prod) | 4 | 16 GB | ~$290 |
| `MO_Standard_E4ds_v5` (memory-intensive) | 4 | 32 GB | ~$430 |

Storage: $0.115/GB/month. Zone-redundant HA doubles compute cost (standby replica).

## Security Considerations

- Server deployed in private delegated subnet — no public internet access.
- Azure AD + password auth enabled; restrict to AD-only for zero-trust deployments.
- TLS 1.2 minimum enforced at server level.
- All connections and disconnections logged for audit trail.
- Admin password generated by Terraform `random_password` and stored in Key Vault — never in code.

## Next Steps

1. Grant `App Configuration Data Reader` or Key Vault `Secrets User` to application identity.
2. Enable Azure Defender for PostgreSQL for threat detection (unusual queries, brute-force).
3. Set up geo-redundant backup and test point-in-time restore.
4. Add read replica in secondary region for global read scaling.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-dbforpostgresql-flexibleserver 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-dbforpostgresql-flexibleserver/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/postgresql-flexible-server/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/db-for-postgre-sql/flexible-server 0.16.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/db-for-postgre-sql/flexible-server/0.16.2/avm/res/db-for-postgre-sql/flexible-server).
