# Azure Cosmos DB for NoSQL (Serverless)

## Summary

Azure Cosmos DB for NoSQL in Serverless capacity mode — pay per RU consumed, no provisioned throughput. Deploys a Cosmos DB account with `EnableServerless` capability, a SQL database, and an `items` container with `/id` partition key and consistent indexing.

## Source

[Azure Cosmos DB serverless](https://learn.microsoft.com/en-us/azure/cosmos-db/serverless)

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
| Container | `items` | Partition: `/id`, TTL disabled |

## Serverless vs Provisioned Throughput

| | Serverless | Provisioned |
|---|---|---|
| Billing | Per RU consumed | Per RU/s reserved |
| Max throughput | 5,000 RU/s burst | Unlimited with scale |
| Single region | Yes | Multi-region available |
| SLA | 99.9% | 99.99% (multi-region) |
| Best for | Dev/test, low/variable traffic | Production, predictable load |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- Cosmos DB account name must be globally unique

## Usage

### Terraform

```bash
cd data/cosmos-db-serverless
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

## Cost Considerations

- Serverless: ~\$0.25 per million RUs consumed
- Storage: ~\$0.25/GB/month
- No minimum spend — idle = \$0

## Security Considerations

- Cosmos DB keys are sensitive outputs — use RBAC (`Cosmos DB Built-in Data Contributor`) for apps
- System-assigned identity enables credential-less data plane access
- Enable firewall rules or Private Endpoint for network isolation in production

## Known Gaps / Post-Deploy Steps

- Network firewall / Private Endpoint not included
- Serverless is single-region only — use Provisioned for multi-region DR
