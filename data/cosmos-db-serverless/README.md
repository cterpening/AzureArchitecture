# Azure Cosmos DB for NoSQL (Serverless)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure Cosmos DB for NoSQL in Serverless capacity mode — pay per RU consumed, no provisioned throughput. Deploys a Cosmos DB account with `EnableServerless` capability, a SQL database, and an `items` container with `/id` partition key and consistent indexing.

## Source

[Azure Cosmos DB serverless](https://learn.microsoft.com/en-us/azure/cosmos-db/serverless)

The optional contact workflow commits an entity and event in one transactional batch, relays the change feed to Service Bus and maintains an idempotent projection. [Transactional outbox deployment and recovery](OUTBOX.md)

The optional retention workflow replicates recent Cosmos data to Azure Tables in two regions. A separately enabled timer retires a source record after checking both archived copies. [Replication, retention and recovery](ARCHIVE.md)

## Category

`data`

## Status

`implemented`

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-cosmos-dev                                   │
│                                                                  │
│  Cosmos DB Account: cosmos-cosmos-dev (NoSQL, Serverless)        │
│   ├─ Consistency: Session                                        │
│   ├─ Identity: SystemAssigned                                    │
│   └─ SQL Database: db-cosmos                                     │
│       └─ Container: items (partition: /id, TTL: -1)             │
└─────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| Cosmos DB Account | `cosmos-{workload}-{env}` | Serverless, NoSQL |
| SQL Database | `db-{workload}` | No throughput provisioned |
| Container | `items` | Partition key `/id`, per-item TTL available, no default expiration |

## Serverless vs Provisioned Throughput

| | Serverless | Provisioned |
|---|---|---|
| Billing | Per RU consumed | Per RU/s reserved |
| Throughput | Up to 5,000 RU/s per physical partition | Configured manual or autoscale throughput, subject to account limits |
| Single region | Yes | Multi-region available |
| Best for | Dev/test, low/variable traffic | Production, predictable load |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- Cosmos DB account name must be globally unique

## Usage

### Terraform

```bash
cd data/cosmos-db-serverless/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.47 | $14.30 | $171.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


Cosmos DB bills for consumed request units and stored data. Retained data and optional monitoring can incur charges when the app is idle. Enabling the outbox also provisions a dedicated S1 plan and a Standard Service Bus namespace. [Azure Cosmos DB pricing](https://azure.microsoft.com/pricing/details/cosmos-db/)

## Security Considerations

- Cosmos DB keys are sensitive outputs — use RBAC (`Cosmos DB Built-in Data Contributor`) for apps
- System-assigned identity enables credential-less data plane access
- Enable firewall rules or Private Endpoint for network isolation in production

## Known Gaps / Post-Deploy Steps

- Network firewall / Private Endpoint not included
- Serverless is single-region only — use Provisioned for multi-region DR

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-documentdb-databaseaccount 0.13.0](https://registry.terraform.io/modules/Azure/avm-res-documentdb-databaseaccount/azurerm/0.13.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/cosmos-db-serverless/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/document-db/database-account 0.21.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/document-db/database-account/0.21.2/avm/res/document-db/database-account). When unspecified, the account uses TLS 1.2, the public endpoint, key-based access, and periodic geo-redundant backups every four hours with eight hours of retention. Database throughput, account capacity mode, failover locations and consistency follow the original starter.
