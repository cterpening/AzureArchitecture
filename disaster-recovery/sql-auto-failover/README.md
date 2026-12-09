# DR for Azure SQL with Auto-Failover Groups

**Pattern #266** | Category: `disaster-recovery` | CAF-compliant

## Overview

Disaster recovery for Azure SQL Database using Auto-Failover Groups. Primary and secondary SQL servers are deployed in different Azure regions, with a failover group providing automatic failover with a 60-minute grace period and a single listener endpoint for applications.

## Architecture

```
Applications → Failover Group Listener Endpoint (fog-sql-dr-dev.database.windows.net)
                        ↓
          ┌─────────────┴───────────────┐
   Primary Server                 Secondary Server
   sql-sql-dr-primary-dev         sql-sql-dr-secondary-dev
   (eastus, read-write)           (westus2, read-only replica)
          └─────────── Async Replication ──────────────┘
```

## Source

[DR for Azure SQL Database with auto-failover groups](https://learn.microsoft.com/en-us/azure/architecture/solutions/sql-failover-group)

## Resources Deployed

| Resource | Name Pattern | Notes |
|----------|-------------|-------|
| Resource Group (Primary) | `rg-sql-dr-primary-dev` | eastus |
| Resource Group (Secondary) | `rg-sql-dr-secondary-dev` | westus2 |
| SQL Server (Primary) | `sql-sql-dr-primary-dev` | TLS 1.2+, SystemAssigned MSI |
| SQL Server (Secondary) | `sql-sql-dr-secondary-dev` | TLS 1.2+, SystemAssigned MSI |
| SQL Database | `db-sql-dr` | GeneralPurpose Gen5 2vCores |
| Auto-Failover Group | `fog-sql-dr-dev` | Automatic failover, 60-min grace |
| Log Analytics | `law-sql-dr-dev` | 90-day retention |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Internal)
- ✅ Managed identity: SystemAssigned on both SQL servers
- ✅ Diagnostic settings: Primary database → Log Analytics (SQLInsights, AutomaticTuning)
- ✅ CAF naming convention: prefix-workload-region-environment

## Usage

```bash
terraform init
terraform plan -var="environment=prod" -var="sql_admin_password=<secure_password>"
terraform apply
```

## Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `location` | `eastus` | Primary Azure region |
| `location_secondary` | `westus2` | Secondary Azure region |
| `environment` | `dev` | Environment tag |
| `workload` | `sql-dr` | Workload name |
| `sql_admin_password` | <supply securely at runtime> | SQL admin password (sensitive) |
| `owner` | `platform-team` | Owner tag |
| `cost_center` | `CC-001` | Cost center tag |

## Notes

- Failover Group provides a single read-write listener that automatically follows the primary
- Grace period of 60 minutes before automatic failover prevents flapping on transient failures
- Applications should connect to the failover group listener, not the server FQDN directly
- Secondary server read-only listener available for offloading read workloads

## Terraform credentials

Inject `TF_VAR_sql_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-sql-server 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-sql-server/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
