# Azure AI Search (Semantic)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure AI Search service (Standard SKU) with semantic ranker enabled, system-assigned managed identity, blob storage indexer source, and RBAC-based credential-less access. The semantic ranker re-ranks results using language understanding to improve relevance for natural-language queries.

## Source

[Azure AI Search — Semantic ranking](https://learn.microsoft.com/en-us/azure/search/semantic-search-overview)

## Category

`ai-ml`

## Status

`implemented`

## Architecture Overview

```
┌────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-srch-dev                                        │
│                                                                     │
│  Azure AI Search: srch-srch-dev (Standard, 1R×1P)                  │
│   ├─ Semantic Ranker: free tier enabled                             │
│   ├─ System-Assigned Identity → Storage Blob Data Reader            │
│   └─ User-Assigned Identity: id-srch-dev                           │
│                                                                     │
│  Storage Account: stsrchdev (Standard LRS)                         │
│   └─ Blob Container: documents  ← indexer data source              │
└────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| Azure AI Search | `srch-{workload}-{env}` | Standard SKU |
| User-Assigned Identity | `id-{workload}-{env}` | For Search service |
| Storage Account | `st{workload}{env}` | Document indexer source |
| Blob Container | `documents` | Private, no public access |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- Standard SKU (or higher) required for semantic ranker
- Post-deploy: create index and indexer via REST API or Azure Portal

## Usage

### Terraform

```bash
cd ai-ml/ai-search-semantic/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az deployment group create \
  --resource-group rg-srch-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=srch
```

## Post-Deploy: Create Index and Semantic Configuration

After deploying, create the index with a semantic configuration:

```bash
# Create index with semantic configuration via REST API
curl -X PUT "https://srch-srch-dev.search.windows.net/indexes/my-index?api-version=2023-11-01" \
  -H "Content-Type: application/json" \
  -H "api-key: <admin-key>" \
  -d '{
    "name": "my-index",
    "fields": [...],
    "semantic": {
      "configurations": [{
        "name": "default",
        "prioritizedFields": {
          "titleField": {"fieldName": "title"},
          "contentFields": [{"fieldName": "content"}]
        }
      }]
    }
  }'
```

## Customization

- Scale replicas for higher query throughput (`replica_count`)
- Scale partitions for larger index size (`partition_count`)
- Add cognitive skills (OCR, key-phrase extraction) via skillset for enriched indexing
- Enable vector search (`vectorSearch`) in the index definition for hybrid semantic+vector queries

## Operational Considerations

- Semantic ranker quota: 1,000 queries/month free; upgrade to standard tier for production
- Index statistics and query latency are available via Azure Monitor
- Use `$select` and `$top` parameters to minimize response payload

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.06 | $245.28 | $2,943.36 |
| Including example usage | $8.53 | $259.31 | $3,111.77 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Standard: ~\$0.101/SU/hour; 1 SU = 1 replica × 1 partition
- Semantic ranker free tier: 1,000 queries/month; beyond that, ~\$1,000/month for standard
- Storage account cost is minimal for metadata indexing

## Security Considerations

- Admin key stored as a sensitive Terraform output — rotate regularly
- Use RBAC (`Search Index Data Contributor`) instead of API keys for apps
- Restrict network access via `public_network_access_enabled = false` + Private Endpoint in production
- System-assigned identity enables credential-less indexer access to Azure resources

## Known Gaps / Post-Deploy Steps

- Index schema, indexer, and skillset must be created via REST API or Portal
- Private Endpoint for search service not included — add for production network isolation
- No vector index configuration included — see Azure AI Search vector search docs

## Next Steps

- Create index with semantic configuration and vector fields
- Add skillset with Azure AI enrichment (OCR, NLP) for document intelligence
- Enable Private Endpoint and disable public access for production

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/ai-search-semantic/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/search/search-service 0.13.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/search/search-service/0.13.1/avm/res/search/search-service).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-search-searchservice 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-search-searchservice/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
