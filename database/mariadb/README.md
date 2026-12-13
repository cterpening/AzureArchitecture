# Azure Database for MariaDB

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Summary

This historical configuration describes an Azure Database for MariaDB server (Basic B_Gen5_1) with SSL enforcement, TLS 1.2, disabled public network access, automatic storage growth, and 7-day backup retention.

## Source

[Azure Database for MariaDB overview](https://learn.microsoft.com/en-us/azure/mariadb/overview)

## Category

`database`

## Status

Historical reference for the service retired on September 19, 2025.

## ⚠️ Retirement Notice

The native Terraform root keeps AzureRM 3.x. Version 3.117.1 represents the MariaDB server and database and exports `AllMetrics` with the legacy `metric` block. AzureRM 4 and 5 removed both MariaDB resources.

Microsoft retired Azure Database for MariaDB on September 19, 2025. Use the linked migration guidance to evaluate Azure Database for MySQL Flexible Server. [Microsoft lifecycle announcement and migration guidance](https://learn.microsoft.com/lifecycle/announcements/azure-products-retirement-september-2025)

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-mariadb-dev                                  │
│                                                                  │
│  MariaDB Server: maria-mariadb-dev (B_Gen5_1, v10.3)            │
│   ├─ SSL: Enforced (TLS 1.2)                                    │
│   ├─ Public network: Disabled                                    │
│   ├─ Auto-grow: Enabled                                          │
│   └─ Backup: 7 days                                              │
│                                                                  │
│  Database: db-mariadb (utf8, utf8_general_ci)                   │
└─────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| MariaDB Server | `maria-{workload}-{env}` | Basic B_Gen5_1, v10.3 |
| Database | `db-{workload}` | utf8 charset |

## Local validation

From the repository root, use Terraform 1.7 or later for the mock plans and the Bicep CLI for template compilation. The Terraform tests supply a fixture credential.

```bash
cd database/mariadb
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
bicep build bicep/main.bicep --stdout
```

## Historical security configuration

The templates disabled public network access and required TLS 1.2. They defined the administrator password as a sensitive Terraform input or secure Bicep parameter. A client network path was outside this starter.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.DBforMariaDB/servers.

**Terraform.** The reviewed Terraform registry has no published workload module for Microsoft.DBforMariaDB/servers. The MySQL flexible server module would replace the database engine.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
