# Azure Cosmos DB for PostgreSQL (Citus)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Azure Cosmos DB for PostgreSQL is on a retirement path. Microsoft recommends Azure Database for PostgreSQL elastic clusters for new projects. This sample describes existing clusters. Validate Citus features, extensions, shard topology and recovery requirements when planning a migration. [Microsoft product guidance](https://learn.microsoft.com/en-us/azure/cosmos-db/postgresql/introduction)

## Summary

Implements the [Azure Cosmos DB for PostgreSQL (Citus)](https://learn.microsoft.com/en-us/azure/cosmos-db/postgresql/introduction) distributed relational database pattern — a Citus cluster with configurable coordinator and worker nodes for horizontal scaling of PostgreSQL workloads, with HA option and Log Analytics integration.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/cosmos-db/postgresql/introduction>
- **Article Title**: Azure Cosmos DB for PostgreSQL

## Category

`database`

## Status

✅ implemented

## Architecture Overview

- **Citus cluster** — the [Terraform defaults](terraform/variables.tf) request one coordinator and two workers, each with 2 vCores and 128 GiB. These settings fall below the [multi-node limits](https://learn.microsoft.com/en-us/azure/cosmos-db/postgresql/resources-compute). Confirm the existing cluster's actual sizes before planning changes.
- **Shard distribution** — shards on worker nodes only (coordinator acts as query router)
- **HA** — optional HA enabled flag (standby on coordinator and each worker)
- **Firewall** — Azure Services allowed; client IP rules configurable separately
- **Log Analytics** — cluster-level diagnostics

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| Citus Cluster | `citus-<project>-<env>-<suffix>` | PG 15, Citus 12.1 |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Terraform ≥ 1.0, Azure CLI ≥ 2.50
- `Microsoft.DBforPostgreSQL` provider registered

## Usage — Terraform

```bash
cd database/cosmos-db-postgresql/terraform
terraform init
terraform plan -var="project_name=mycitus" -var="environment=dev" -var="admin_password=<password>"
terraform apply -var="project_name=mycitus" -var="environment=dev" -var="admin_password=<password>"
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `coordinator_vcores` | `2` | Coordinator vCore count |
| `node_count` | `2` | Worker node count (0 = single-node) |
| `node_vcores` | `2` | Worker vCore count |
| `ha_enabled` | `false` | Enable HA standby replicas |

## Security Considerations

- Admin password passed as sensitive variable; use Key Vault in production
- Firewall: only Azure Services (0.0.0.0) — add client IP rules as needed
- TLS enforced by default; no plain-text connections

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


For an eligible existing cluster in East US 2, the [reviewed alternative](../../scripts/cost-estimates/EVIDENCE.md#alternatives-to-the-published-medium-subtotal) uses 4 vCores per node, 128 GiB on the coordinator and 512 GiB on each of two workers. At December 13, 2026 USD retail rates, **$1,329.04 per month** covers 730 hours of compute, 1,152 GiB of provisioned storage and the $13.80 log example above. Add any standby nodes, backups and networking separately.

## Known Gaps

- Private endpoint not configured
- Read replica not configured
- pgBouncer connection pooling available as cluster parameter

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.DBforPostgreSQL/serverGroupsv2.

**Terraform.** The reviewed Terraform registry has no published workload module for Microsoft.DBforPostgreSQL/serverGroupsv2. PostgreSQL Flexible Server uses a different resource model from the original distributed cluster.
