# Azure Cosmos DB Multi-Region Write

> **Source**: [Azure Architecture Center — Globally distributed applications using Cosmos DB](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/globally-distributed-mission-critical-applications-using-cosmos-db)
> **Category**: Data
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

This pattern deploys **Azure Cosmos DB** configured for multi-region writes — enabling applications to write to any region with low latency while maintaining global consistency. The configuration supports configurable consistency levels, geo-redundant backups, dynamic database/container provisioning, and RBAC-based data access.

## Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│ Resource Group: rg-<project>-<env>-<suffix>                          │
│                                                                      │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │           Azure Cosmos DB Account (GlobalDocumentDB)          │   │
│  │                                                              │   │
│  │  Primary Write Region: eastus (priority 0)                   │   │
│  │  Failover Region:      westus (priority 1)                   │   │
│  │                                                              │   │
│  │  Multi-Write: ✅  Consistency: Session                       │   │
│  │  Backup: Periodic, 4h interval, 8h retention, Geo redundancy │   │
│  │                                                              │   │
│  │  ┌─────────────────────────────────────────────────────────┐ │   │
│  │  │  Database: app-db                                        │ │   │
│  │  │  ┌──────────────────┐  ┌──────────────────────────────┐ │ │   │
│  │  │  │  Container:items │  │  Container: sessions          │ │ │   │
│  │  │  │  PK: /id         │  │  PK: /userId                  │ │ │   │
│  │  │  │  400 RU/s        │  │  400 RU/s                     │ │ │   │
│  │  │  └──────────────────┘  └──────────────────────────────┘ │ │   │
│  │  └─────────────────────────────────────────────────────────┘ │   │
│  └──────────────────────────────────────────────────────────────┘   │
│                                                                      │
│  ┌──────────────┐  ┌──────────────────┐  ┌──────────────────────┐  │
│  │  Key Vault   │  │  Log Analytics   │  │  User Identity       │  │
│  └──────────────┘  └──────────────────┘  └──────────────────────┘  │
└──────────────────────────────────────────────────────────────────────┘
```

## Resources Deployed

| Resource | Type | Purpose |
|----------|------|---------|
| Cosmos DB Account | `azurerm_cosmosdb_account` | Multi-region NoSQL database |
| SQL Databases | `azurerm_cosmosdb_sql_database` | Logical database partitions |
| SQL Containers | `azurerm_cosmosdb_sql_container` | Per-entity collections |
| Key Vault | `azurerm_key_vault` | Secrets management |
| Log Analytics | `azurerm_log_analytics_workspace` | Query + diagnostic logs |
| User Identity | `azurerm_user_assigned_identity` | RBAC data access |

## CAF Compliance

- **Naming**: `cosmos-`, `kv-`, `log-`, `id-`
- **Tagging**: 6 mandatory tags
- **Identity**: Cosmos DB Contributor role via RBAC SQL role assignment
- **Backup**: Periodic geo-redundant backups
- **Monitoring**: Data plane, control plane, query statistics → Log Analytics

## Consistency Levels

| Level | RPO | Latency | Best For |
|-------|-----|---------|---------|
| Strong | 0 | Higher | Financial, inventory |
| BoundedStaleness | Configurable | Low | Near-real-time feeds |
| **Session** | Per-session | Low | **Most web apps (default)** |
| ConsistentPrefix | Low | Low | Social media, event feeds |
| Eventual | Low | Lowest | Counters, non-critical |

## Deployment

```bash
cd data/cosmos-db-multi-region

cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

## References

- [Cosmos DB global distribution](https://learn.microsoft.com/en-us/azure/cosmos-db/distribute-data-globally)
- [Consistency levels](https://learn.microsoft.com/en-us/azure/cosmos-db/consistency-levels)
- [Multi-region writes](https://learn.microsoft.com/en-us/azure/cosmos-db/multi-region-writes)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-documentdb-databaseaccount 0.13.0](https://registry.terraform.io/modules/Azure/avm-res-documentdb-databaseaccount/azurerm/0.13.0). The account denies public access. Its virtual-network filter stays off when no subnet allow-list is supplied. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
