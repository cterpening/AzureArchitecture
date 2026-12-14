# Azure SQL Database Elastic Pools

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Implements the [Azure SQL Database Elastic Pools](https://learn.microsoft.com/en-us/azure/azure-sql/database/elastic-pool-overview) multi-tenant database pattern — a shared DTU resource pool across multiple tenant databases to optimise cost and manage resource bursts, with AAD authentication, managed identity, and Log Analytics diagnostics.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/azure-sql/database/elastic-pool-overview>
- **Article Title**: Azure SQL Database elastic pools

## Category

`database`

## Status

✅ implemented

## Architecture Overview

- **Azure SQL Server** — logical server v12, TLS 1.2, AAD admin, system-assigned identity
- **Elastic Pool (Standard 100 DTU)** — shared compute resources across tenant databases
- **Tenant Databases (A, B, C)** — three sample databases assigned to the pool with per-DB min/max DTU (0–50)
- **Log Analytics** — SQL security audit events and basic metrics

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| SQL Server | `sql-<project>-<env>-<suffix>` | v12, TLS 1.2 |
| Elastic Pool | `ep-<project>-<env>-<suffix>` | Standard 100 DTU |
| SQL DB (tenant-a) | `sqldb-<project>-tenant-a` | ElasticPool SKU |
| SQL DB (tenant-b) | `sqldb-<project>-tenant-b` | ElasticPool SKU |
| SQL DB (tenant-c) | `sqldb-<project>-tenant-c` | ElasticPool SKU |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Terraform ≥ 1.0, Azure CLI ≥ 2.50
- `Microsoft.Sql` resource provider registered

## Usage — Terraform

```bash
cd database/sql-elastic-pools/terraform
terraform init
terraform plan \
  -var="project_name=mypool" \
  -var="environment=dev" \
  -var="sql_admin_password=<secure-password>"
terraform apply \
  -var="project_name=mypool" \
  -var="environment=dev" \
  -var="sql_admin_password=<secure-password>"
```

## Usage — Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-mypool-dev --location eastus
az deployment group create \
  --resource-group rg-mypool-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=mypool environment=dev sqlAdminPassword='<secure-password>'
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `pool_capacity_dtu` | `100` | Total pool DTU capacity |
| `pool_max_size_gb` | `100` | Pool max size in GB |
| `db_min_dtu` | `0` | Min DTU per database |
| `db_max_dtu` | `50` | Max DTU per database |

## Security Considerations

- SQL Server uses AAD admin (current deployment principal)
- Managed identity enabled for SQL Server
- Firewall allows Azure Services only (0.0.0.0/0.0.0.0)
- TLS 1.2 minimum enforced
- `license_type = LicenseIncluded` — no BYOL assumptions

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $7.25 | $220.52 | $2,646.25 |
| Including example usage | $7.70 | $234.32 | $2,811.85 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Standard Pool 100 DTU: ~$150/month for the pool
- Each additional database in the pool: $0 (share the pool DTU)
- Log Analytics: ~$2–5/month for SQL audit logs

## Known Gaps

- Private endpoint not configured — add `azurerm_private_endpoint` for VNet-connected scenarios
- Elastic Job Agent not configured — add for cross-database job orchestration
- Read replica / geo-replication not configured

## Terraform credentials

Inject `TF_VAR_sql_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-sql-server 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-sql-server/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/sql-elastic-pools/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/sql/server 0.23.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/sql/server/0.23.2/avm/res/sql/server). The module writes the Default SQL connection policy and a TLS 1.2 minimum when omitted. Set connectionPolicy to its deployed value when adopting a server with a custom policy. Existing administrator principals and native auditing follow the original.
