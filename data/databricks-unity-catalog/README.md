# Azure Databricks Unity Catalog

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure Databricks workspace (Premium SKU) with VNet injection, ADLS Gen2 storage for Unity Catalog metastore, and secure-cluster connectivity. Unity Catalog provides a unified governance layer for all data assets — tables, files, models, and functions — across multiple workspaces.

## Source

[Azure Databricks Unity Catalog documentation](https://learn.microsoft.com/en-us/azure/databricks/data-governance/unity-catalog/)

## Category

`data`

## Status

`implemented`

## Architecture Overview

```
┌────────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-dbx-dev                                             │
│                                                                         │
│  VNet: vnet-dbx-dev (10.20.0.0/16)                                      │
│   ├─ Public Subnet: snet-dbx-pub-dev (10.20.1.0/24)  ← NSG             │
│   └─ Private Subnet: snet-dbx-prv-dev (10.20.2.0/24) ← NSG             │
│       Both delegated: Microsoft.Databricks/workspaces                   │
│                                                                         │
│  Databricks Workspace: dbw-dbx-dev (Premium, No Public IP)             │
│                                                                         │
│  Storage Account: stdbxdevuc (ADLS Gen2, HNS enabled)                  │
│   └─ Filesystem: unity-catalog  ← Metastore root storage               │
└────────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| Virtual Network | `vnet-{workload}-{env}` | 10.20.0.0/16 |
| Public Subnet | `snet-dbx-pub-{env}` | Databricks public, NSG-protected |
| Private Subnet | `snet-dbx-prv-{env}` | Databricks private, NSG-protected |
| NSG | `nsg-dbx-{workload}-{env}` | Shared NSG for both subnets |
| Databricks Workspace | `dbw-{workload}-{env}` | Premium SKU, VNet-injected |
| Storage Account | `stdbx{env}uc` | ADLS Gen2 for Unity Catalog |
| ADLS Filesystem | `unity-catalog` | Metastore root storage |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- `Microsoft.Databricks` resource provider registered
- Premium SKU required for Unity Catalog
- Post-deploy: configure Unity Catalog metastore via Databricks account console

## Usage

### Terraform

```bash
cd data/databricks-unity-catalog/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az deployment group create \
  --resource-group rg-dbx-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=dbx
```

## Post-Deploy: Enable Unity Catalog

Unity Catalog metastore creation and workspace assignment is performed via the Databricks Account Console or CLI:

```bash
# Create metastore (one per region)
databricks metastores create \
  --name "primary-metastore" \
  --storage-root "abfss://unity-catalog@<storage>.dfs.core.windows.net/" \
  --region eastus2

# Assign workspace to metastore
databricks metastores assign \
  --workspace-id <workspace-numeric-id> \
  --metastore-id <metastore-id> \
  --default-catalog-name main
```

## Customization

- Change `databricks_sku` to `standard` for basic workloads (Unity Catalog requires `premium`)
- Add `azurerm_databricks_access_connector` for managed identity-based ADLS access
- Add Private Endpoint to workspace for fully private connectivity
- Scale pool sizes via cluster policies in Databricks

## Operational Considerations

- Unity Catalog metastore is region-scoped — one per Azure region per account
- Use Access Connector (managed identity) instead of service principals for storage access
- Enable diagnostic settings on the workspace for audit log streaming to Log Analytics

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.75 | $22.93 | $275.10 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- DBUs billed per cluster hour; workspace itself has no fixed cost
- Premium SKU enables Unity Catalog, row/column-level security, and audit logs
- ADLS Gen2 for metastore is minimal cost (metadata only)

## Security Considerations

- VNet injection (`no_public_ip = true`) removes public IPs from cluster VMs
- NSG association is required by Databricks when using VNet injection
- Unity Catalog enforces column-level security and row filters per identity
- Apply managed identity (Access Connector) for credential-less ADLS access

## Known Gaps / Post-Deploy Steps

- Unity Catalog metastore must be created via account console (API only, no Terraform yet in AzureRM 3.x)
- Access Connector resource not included — add `azurerm_databricks_access_connector` for production
- Cluster policies and pools not included — define via Databricks Terraform provider post-deploy

## Next Steps

- Add `azurerm_databricks_access_connector` with Storage Blob Data Contributor role on ADLS
- Configure Unity Catalog metastore via Databricks Account API
- Add Private Endpoint for workspace for fully private connectivity
- Define cluster policies for cost governance

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-databricks-workspace 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-databricks-workspace/azurerm/0.6.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/databricks-unity-catalog/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/databricks/workspace 0.12.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/databricks/workspace/0.12.1/avm/res/databricks/workspace). For settings omitted by the original workspace, the variant enables secure cluster connectivity without public compute IPs, uses Standard_GRS for managed storage, and selects the 10.139 managed VNet prefix. The workspace front end remains public. An explicit networking or encryption setting in the original takes precedence.
