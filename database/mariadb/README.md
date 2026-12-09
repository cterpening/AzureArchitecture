# Azure Database for MariaDB

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Summary

This historical configuration describes an Azure Database for MariaDB server (Basic B_Gen5_1) with SSL enforcement, TLS 1.2, disabled public network access, automatic storage growth, and 7-day backup retention.

## Source

[Azure Database for MariaDB overview](https://learn.microsoft.com/en-us/azure/mariadb/overview)

## Category

`database`

## Status

`implemented`

## ⚠️ Retirement Notice

The native Terraform root keeps AzureRM 3.x. Version 3.117.1 represents the MariaDB server and database and exports `AllMetrics` with the legacy `metric` block. AzureRM 4 and 5 removed both MariaDB resources. Run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate`, and `terraform -chdir=terraform test` in this directory to check the historical configuration with mock providers.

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

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- Server name must be globally unique
- Admin password must meet complexity requirements

## Usage

### Terraform

```bash
cd database/mariadb
terraform -chdir=terraform init
terraform -chdir=terraform plan -var-file=terraform.tfvars.example -var="admin_password=<secure-pw>"
terraform -chdir=terraform apply -var-file=terraform.tfvars.example -var="admin_password=<secure-pw>"
```

## Cost Considerations

- Basic B_Gen5_1: ~\$0.028/hour (~\$20/month)
- Storage: ~\$0.10/GB/month (5 GB minimum)

## Security Considerations

- Public network access disabled — use VNet service endpoint or Private Endpoint to connect
- SSL enforced with TLS 1.2 minimum
- Store admin password in Key Vault — never in tfvars files

## Known Gaps / Post-Deploy Steps

- VNet service endpoint or Private Endpoint not included
- Firewall rules not included (public access disabled)
- **Migration path**: Azure Database for MariaDB → Azure Database for MySQL Flexible Server

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.DBforMariaDB/servers.

**Terraform.** The reviewed Terraform registry has no published workload module for Microsoft.DBforMariaDB/servers. The MySQL flexible server module would replace the database engine.
