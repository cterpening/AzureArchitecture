# SQL Database security module

The [Rocket RDRS pilot](mainframe-cdc/rdrs/) checks Db2 replication, apply ordering and restart evidence on Azure SQL.

The [z/OS online transfer pilot](zos-oltp/) replays a sanitized terminal trace on private Azure SQL and reconciles commit, backout and balances.

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Provision a single-region SQL logical server and DTU database in an existing resource group. Both [Terraform](terraform/main.tf) and [Bicep](bicep/main.bicep) configure a Microsoft Entra administrator, SQL authentication, TLS 1.2, transparent data encryption, backup policies and optional private connectivity, audit destinations and diagnostics.

## Terraform

The optional [mainframe pricing refactor](mainframe-refactor/) compares a fixed-record COBOL transaction with a Java AKS workload and a private SQL shadow database before scheduler cutover.

The optional [polyglot commerce scenario](polyglot/) connects a Cosmos DB product catalog to transactional SQL orders through independently hosted APIs and Azure API Management.

Use Terraform 1.11 or later with AzureRM 5.16.0. The calling root supplies its subscription and configures the AzureRM provider. The following block is an example for a repository-root caller.

```hcl
provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
}

variable "sql_admin_password" {
  type      = string
  sensitive = true
  ephemeral = true
}

module "sql_security" {
  source                     = "./database/sql-database-security-module/terraform"
  resource_group_name        = var.resource_group_name
  location                   = "eastus"
  sql_server_name            = var.sql_server_name
  sql_admin_username         = var.sql_admin_username
  sql_admin_password         = var.sql_admin_password
  sql_aad_admin_login        = var.sql_aad_admin_login
  sql_aad_admin_object_id    = var.sql_aad_admin_object_id
  private_endpoint_subnet_id = var.private_endpoint_subnet_id
  vnet_id                    = var.vnet_id
  log_analytics_workspace_id = var.log_analytics_workspace_id
}
```

For a standalone root, configure the provider in a local `providers.tf` file and start with the [example variables](terraform/terraform.tfvars.example). Supply the password to plan and apply from a secret store using `TF_VAR_sql_admin_password`. The module uses the provider's write-only password argument. Increment `sql_admin_password_version` when changing the password. Configure the globally unique server name and the Entra administrator for the destination tenant. Run `terraform -chdir=terraform init` and `terraform -chdir=terraform plan` before applying.

## What the inputs control

- The default S0 database uses 30-day short-term retention. Basic uses seven days. Production enables four weekly, 12 monthly and seven yearly backups when long-term retention is enabled. Confirm regional SKU availability for zone redundancy and planned backups.
- Private mode disables the SQL public endpoint. Supply a subnet ID for the private endpoint, and a VNet ID for the private DNS zone and link. Supply both for the DNS zone group. In sovereign clouds set `private_dns_zone_name` to the appropriate suffix. With neither ID the server is isolated. Public mode creates the Azure-wide `AllowAzureServices` rule, including services in other customers' subscriptions.
- The optional audit storage account accepts the server identity. Set `audit_storage` to the existing account's full ID and HTTPS blob endpoint. The deployer needs role-assignment permissions. Allow the new Storage Blob Data Contributor grant to propagate before testing audit delivery. The Bicep implementation uses the storage key. With a workspace, Terraform sends server auditing through the master database diagnostic setting and adds separate workload database diagnostics. Confirm current diagnostic categories for the selected database offering. [Microsoft SQL auditing with managed identity](https://learn.microsoft.com/azure/azure-sql/database/auditing-managed-identity)
- SQL security alerts, retained backups, the database, private endpoints, storage and workspace ingestion can incur charges. The module leaves database-level application grants and geo-replication to the workload owner. [Bicep deployment and verification guide](DEPLOYMENT.md)

## Existing resources and validation

Use one provisioning tool per resource. For a Bicep-to-Terraform transition, match the deployed configuration and preserve any existing `CreatedDate` or business tags through the `tags` map. Import the server and database at `module.sql_security.azurerm_mssql_server.main` and `module.sql_security.azurerm_mssql_database.main`. Import existing security alerts, diagnostics, firewall rules or private connectivity objects at their matching conditional addresses (index `[0]`). For auditing, AzureRM expects the server child ID ending in `extendedAuditingSettings/default`, while Bicep writes `auditingSettings/default`. Read and compare the existing audit settings at both endpoints. Import the extended policy when present, or stage the identity grant and policy and verify uninterrupted audit delivery during cutover. [AzureRM auditing import reference](https://registry.terraform.io/providers/hashicorp/azurerm/4.58.0/docs/resources/mssql_server_extended_auditing_policy#import) Database encryption and backup policies are inline on the database, and the endpoint manages its DNS zone group. Coordinate the initial write-only password version with the current secret owner. Review plan differences, particularly the storage audit identity transition, before applying. [Terraform resource addresses](https://developer.hashicorp.com/terraform/cli/state/resource-addressing)

From this directory run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate` and `terraform -chdir=terraform test` for credential-free mocked plans. These check private/public cases, Basic retention, long-term retention, optional destinations and DNS wiring. Verify data access, audit emission, key rotation and restore in the target environment.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-res-sql-server 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-sql-server/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/sql-database-security-module/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/sql/server 0.23.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/sql/server/0.23.2/avm/res/sql/server). The module writes the Default SQL connection policy and a TLS 1.2 minimum when omitted. Set connectionPolicy to its deployed value when adopting a server with a custom policy. Existing administrator principals and native auditing follow the original.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.48 | $14.72 | $176.62 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
