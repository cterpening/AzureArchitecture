# Azure Database for MariaDB

## Summary

Azure Database for MariaDB (Basic B_Gen5_1) with SSL enforcement, TLS 1.2, public network access disabled, automatic storage growth, and 7-day backup retention. Note: Azure Database for MariaDB is scheduled for retirement on September 19, 2025 — consider migrating to Azure Database for MySQL Flexible Server.

## Source

[Azure Database for MariaDB overview](https://learn.microsoft.com/en-us/azure/mariadb/overview)

## Category

`database`

## Status

`implemented`

## ⚠️ Retirement Notice

Azure Database for MariaDB is **retiring on September 19, 2025**. For new workloads, use Azure Database for MySQL Flexible Server which supports MariaDB-compatible workloads. Existing MariaDB servers should be migrated.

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
terraform init
terraform plan -var-file=terraform.tfvars.example -var="admin_password=<secure-pw>"
terraform apply -var-file=terraform.tfvars.example -var="admin_password=<secure-pw>"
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
