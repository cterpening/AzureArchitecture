# Microsoft Purview Data Governance

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Enterprise data governance platform using Microsoft Purview to scan, classify, and catalog data assets across Azure Storage, SQL, and other data sources. Provides a unified data map, glossary, and lineage tracking.

## Source

[Microsoft Purview documentation](https://learn.microsoft.com/en-us/azure/purview/overview)

## Category

`data`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **Microsoft Purview Account** — managed Purview instance with System-assigned MSI
- **Azure Storage Account** — data lake scanned by Purview
- **Event Hub Namespace + Hub** — Purview Kafka-compatible notifications
- **Log Analytics Workspace** — audit and scan diagnostics

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_purview_account` | Central governance catalog |
| `azurerm_storage_account` | Data asset to be scanned |
| `azurerm_eventhub_namespace` | Kafka notifications for Purview events |
| `azurerm_eventhub` | Purview notifications hub |
| `azurerm_log_analytics_workspace` | Diagnostics sink |
| `azurerm_role_assignment` | Purview MSI → Storage Blob Data Reader |

## Prerequisites

- Azure subscription with `Microsoft.Purview` resource provider registered
- Contributor rights on target resource group
- Terraform >= 1.0, AzureRM provider 5.16.0

## Usage

```bash
cd data/purview-data-governance/terraform
terraform init
terraform apply -var="project_name=myproj" -var="environment=dev"
```

## Customization

- Change `location` to a supported Purview region
- Add additional RBAC assignments to scan SQL/Cosmos/ADX sources
- Configure scan rules and classification labels in the Purview portal after provisioning

## Operational Considerations

- Purview scans are triggered manually or on a schedule via portal/REST API
- Managed resource group (`mrg-*`) is created automatically by Purview
- Enable Purview Private Link for network isolation

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.72 | $21.90 | $262.80 |
| Including example usage | $1.18 | $35.93 | $431.21 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Purview billing based on Data Map capacity units and scan compute
- Event Hub Standard tier: minimal cost at low throughput

## Security Considerations

- Purview MSI granted only `Storage Blob Data Reader` (least privilege)
- Purview catalog endpoint is HTTPS only
- Enable private endpoints for production deployments

## Known Gaps

- Scan rule sets and classification rules must be configured post-deployment via portal/API
- Private endpoint configuration not included in this baseline

## Next Steps

- Add Azure SQL, Cosmos DB, ADLS Gen2 scan sources
- Configure Purview collections and access policies
- Integrate with Microsoft Entra ID for data catalog access control

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-purview-account 0.1.0](https://registry.terraform.io/modules/Azure/avm-res-purview-account/azure/0.1.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/purview-data-governance/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-hub/namespace 0.15.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-hub/namespace/0.15.3/avm/res/event-hub/namespace). For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Check each Event Hub’s namespace ARM ID, partition count, and retention in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
