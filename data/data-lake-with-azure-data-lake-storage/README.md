# Data lake with Azure Data Lake Storage

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
This implementation provides a reusable Azure data lake foundation based on Azure Data Lake Storage Gen2. It establishes a secure landing zone for raw, curated, and consumption data zones, with monitoring, encryption, lifecycle controls, and optional hierarchical namespace-enabled storage practices aligned to the Azure Architecture Center data lake scenario.

## Source
- Browse Index: https://learn.microsoft.com/en-us/azure/architecture/browse/
- Original Source Article: https://learn.microsoft.com/en-us/azure/architecture/data-guide/scenarios/data-lake
- Article Title: Data lake with Azure Data Lake Storage
- Source Status: In Progress

## Classification
- Category: data
- Implementation Status: in-progress
- Solution Slug: `data-lake-with-azure-data-lake-storage`

## Architecture Overview
This solution models a foundational enterprise data lake using Azure Data Lake Storage Gen2 as the primary storage layer. The deployment creates a storage account with hierarchical namespace enabled, logical containers for data lifecycle stages, monitoring resources, and security-oriented configuration. The pattern is intended to support upstream ingestion and downstream analytics services such as Azure Data Factory, Azure Synapse Analytics, Databricks, Microsoft Fabric, or custom processing platforms.

## Key Features
- Azure Data Lake Storage Gen2 account with hierarchical namespace
- Separate containers for raw, curated, and consumption zones
- Log Analytics and Application Insights for operational visibility
- Optional Key Vault for secret and configuration management
- Storage lifecycle and retention controls
- Network access and TLS hardening configuration
- Reusable Terraform and Bicep deployment paths

## Deployed Azure Resources
- Resource Group (`Microsoft.Resources/resourceGroups`)
- Storage Account with Data Lake Storage Gen2 (`Microsoft.Storage/storageAccounts`)
- Blob Containers / Filesystem-style logical zones:
  - `raw`
  - `curated`
  - `consumption`
  - `archive`
- Log Analytics Workspace (`Microsoft.OperationalInsights/workspaces`)
- Application Insights (`Microsoft.Insights/components`)
- Key Vault (`Microsoft.KeyVault/vaults`)
- Optional role assignments for storage data access

## Prerequisites
- Azure subscription
- Azure CLI or Azure PowerShell
- Terraform >= 1.0 for Terraform deployment
- Azure CLI with Bicep support for Bicep deployment
- Permissions to create resource groups, storage, monitoring, and Key Vault resources

## Architecture Components
### Storage Layer
Azure Data Lake Storage Gen2 is the central persistence layer. Hierarchical namespace is enabled to support directory semantics and analytics-friendly access patterns. Blob and container soft delete provide recovery for accidental deletion. Azure supports blob versioning only on flat-namespace accounts. [Azure Storage versioning support](https://learn.microsoft.com/en-us/azure/storage/blobs/versioning-overview#feature-support)

### Data Zones
The implementation creates distinct logical zones:
- **Raw**: immutable or near-immutable landing area for source data
- **Curated**: cleaned, standardized, and transformed datasets
- **Consumption**: business-ready or application-facing datasets
- **Archive**: retained historical datasets and exports

### Monitoring Layer
Log Analytics and Application Insights provide telemetry, diagnostics, and operational observability for supporting services and deployment health.

### Security Layer
The solution enforces HTTPS-only access, minimum TLS version requirements, blob public access restrictions, and integrates Key Vault for sensitive values where needed.

## Configuration Options
Key parameters include:
- `project_name` / `projectName`
- `environment`
- `location`
- `storage_replication_type`
- `container_names`
- `log_retention_days`
- `enable_key_vault`
- `tags`

These values can be adjusted to fit naming standards, resiliency requirements, and organizational policies.

## Security Considerations
- Enable least-privilege RBAC for data producers and consumers
- Restrict network access using private endpoints or firewall rules in higher-security environments
- Keep public blob access disabled
- Store secrets and connection information in Key Vault instead of source files
- Apply customer-managed keys if compliance requires additional encryption control
- Add Microsoft Defender for Storage and diagnostic settings in production environments

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Logs or secrets only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Logs or secrets only | $0.38 | $11.53 | $138.36 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->

Primary cost drivers include:
- Storage capacity and transaction volume
- Selected replication type (LRS, ZRS, GRS, etc.)
- Log Analytics ingestion and retention
- Key Vault operations
- Additional networking controls such as private endpoints

Cost can be optimized by:
- Applying lifecycle rules to archive or tier older data
- Using lower-cost replication where business requirements allow
- Limiting monitoring retention to operationally necessary values

## Operational Considerations
- Validate naming, tags, and retention settings before deployment
- Integrate ingestion and transformation services separately from the base data lake
- Add diagnostics and alert rules during production hardening
- Review access paths for batch analytics, interactive analytics, and downstream applications
- Plan governance for schema evolution, folder standards, and retention ownership

## Known Gaps
- This initial implementation focuses on the foundational storage platform, not end-to-end ingestion pipelines
- Private endpoints, CMK, and advanced policy enforcement are not yet fully modeled
- Downstream analytics services such as Synapse, Databricks, or Fabric are not yet included
- Fine-grained ACL examples are not yet documented

## Next Steps
- Add private networking and optional managed virtual network patterns
- Extend RBAC and ACL guidance for producer and consumer personas
- Add sample ingestion and analytics integration examples
- Add Terraform and Bicep validation outputs and example deployment walkthroughs

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-storage-storageaccount 0.11.0](https://registry.terraform.io/modules/Azure/avm-res-storage-storageaccount/azurerm/0.11.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/data-lake-with-azure-data-lake-storage/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/storage/storage-account/blob-service/container 0.3.5](https://github.com/Azure/bicep-registry-modules/tree/avm/res/storage/storage-account/blob-service/container/0.3.5/avm/res/storage/storage-account/blob-service/container). Both Bicep templates map the original replication option to a valid Standard SKU. The Gen2 hierarchical namespace uses seven-day blob and container soft delete with versioning disabled. The second scenario exercises Standard_GZRS, Cool tier, and custom containers.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` and `Transaction` through `enabled_metric`. Key Vault explicitly uses access policies. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
