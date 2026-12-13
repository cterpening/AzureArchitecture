# Azure Database for MySQL Flexible Server

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

This pattern provisions a production-ready Azure Database for MySQL Flexible Server instance. It includes granular database engine configuration (`require_secure_transport = ON` and optimized `innodb_buffer_pool_size`), configurable SameZone High Availability, automated 7-day backups, a dedicated utf8mb4 database, and diagnostic logging (Slow Query Logs and Audit Logs) streaming to Log Analytics.

## Source

[Azure Database for MySQL Flexible Server documentation](https://learn.microsoft.com/en-us/azure/mysql/flexible-server/overview)

## Category

`database`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **MySQL Flexible Server (MySQL 8.0.21)** — Fully managed Linux-based MySQL instance deployed in Availability Zone 1 with burstable or general-purpose compute tiers.
- **Server Configurations** — Explicitly enforces TLS/SSL encryption (`require_secure_transport = ON`) and custom InnoDB memory pool sizing.
- **Flexible Database** — Default application database configured with `utf8mb4` character set and `utf8mb4_unicode_ci` collation for multi-language and emoji support.
- **High Availability & Backups** — Optional SameZone standby replica and automated daily backups with 7-day retention.
- **Observability** — Direct diagnostic log streaming for Audit and Slow Query logs into Log Analytics.

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Logical resource container |
| `azurerm_mysql_flexible_server` | Managed MySQL 8.0 Flexible Server host |
| `azurerm_mysql_flexible_server_configuration` (x2) | Parameter configuration for secure transport and InnoDB buffer pool |
| `azurerm_mysql_flexible_database` | MySQL database schema (`utf8mb4`) |
| `azurerm_log_analytics_workspace` | Centralized workspace for diagnostics and telemetry |
| `azurerm_monitor_diagnostic_setting` | Diagnostic streaming for Slow Queries, Audits, and Metrics |

## Prerequisites

- Azure subscription
- Terraform >= 1.3.0 (AzureRM 5.16.0) or Azure CLI >= 2.45.0
- Registered resource providers: `Microsoft.DBforMySQL`, `Microsoft.OperationalInsights`, `Microsoft.Insights`

## Usage

### Terraform

```bash
cd database/mysql-flexible-server/terraform
terraform init
terraform plan -var="project_name=mymysql" -var="environment=dev" -var="admin_password=YourSecurePassword123!"
terraform apply -var="project_name=mymysql" -var="environment=dev" -var="admin_password=YourSecurePassword123!"
```

### Bicep

```bash
cd database/mysql-flexible-server/bicep
az group create --name rg-mymysql-dev --location eastus
az deployment group create \
  --resource-group rg-mymysql-dev \
  --template-file main.bicep \
  --parameters projectName=mymysql environment=dev adminPassword='YourSecurePassword123!'
```

## Customization

- **High Availability**: Set `enable_ha = true` to enable SameZone automatic failover standby instances.
- **SKU Tier**: Update `sku_name` from `B_Standard_B1ms` (Burstable) to `GP_Standard_D2ds_v4` or `MO_Standard_E4ds_v4` for production scale.
- **Server Parameters**: Add custom `azurerm_mysql_flexible_server_configuration` resources for connection timeouts, max connections, or query cache rules.
- **Private Access**: Deploy inside a delegated VNet subnet by specifying `delegated_subnet_id` and private DNS zone.

## Operational Considerations

- **Slow Query Logging**: Slow query logs are routed to Log Analytics for indexing and alerting on query execution spikes.
- **Buffer Pool Sizing**: Adjust `innodb_buffer_pool_size` proportionally when scaling compute tiers up or down.
- **Maintenance Windows**: Define scheduled maintenance windows to control when managed platform patching occurs.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.41 | $12.41 | $148.92 |
| Including example usage | $0.86 | $26.21 | $314.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- **Burstable B-Series**: `B_Standard_B1ms` is an economical entry tier for dev/test environments.
- **Storage**: Storage autogrowth can be configured to prevent out-of-space downtime.
- **High Availability**: Enabling HA provisions a standby compute instance, doubling compute costs.

## Security Considerations

- **Secure Transport**: `require_secure_transport = ON` forces TLS 1.2+ for all incoming database client connections.
- **Credential Protection**: Admin password is treated as sensitive in Terraform and `@secure()` in Bicep.
- **Audit Logging**: `MySqlAuditLogs` track connection events, schema changes, and administrative actions.

## Known Gaps

- Firewall rules and Virtual Network delegation are omitted for simplicity in this baseline; ensure firewall IP rules or private endpoint / VNet delegation are configured before public exposure.
- Azure AD / Entra ID authentication integration is not enabled in this base configuration.

## Next Steps

- Integrate Azure Key Vault for admin password generation and rotation.
- Attach delegated subnet for complete private network isolation.
- Configure Microsoft Defender for Cloud for Advanced Threat Protection on Open-Source Databases.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-dbformysql-flexibleserver 0.1.9](https://registry.terraform.io/modules/Azure/avm-res-dbformysql-flexibleserver/azurerm/0.1.9). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/mysql-flexible-server/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/db-for-my-sql/flexible-server 0.5.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/db-for-my-sql/flexible-server/0.5.0/avm/res/db-for-my-sql/flexible-server). MySQL uses 32 GiB, the 360-IOPS baseline and storage autogrowth. AVM 0.5.0 leaves the existing Defender configuration under operator control. This release leaves Defender for Databases under the operator's control. Subsequent releases always write its configuration.
