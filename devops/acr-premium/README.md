# Azure Container Registry Premium (Geo-Replication)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
Azure Container Registry (ACR) Premium SKU with geo-replication across multiple Azure regions. Includes system-assigned managed identity, disabled admin user, and diagnostic settings forwarded to Log Analytics.

## Source
[Azure Container Registry geo-replication](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-geo-replication)

## Category
devops

## Status
✅ implemented

## Architecture Overview
A single ACR Premium registry is deployed in the primary region. Replication records push the registry to secondary regions for low-latency pulls. A Log Analytics workspace captures login and repository audit events.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_container_registry` | Premium ACR with system-assigned identity |
| `azurerm_container_registry` geo-replications | Replica entries per secondary location |
| `azurerm_log_analytics_workspace` | Workspace for diagnostic logs |
| `azurerm_monitor_diagnostic_setting` | Diagnostic settings for ACR |

## Prerequisites
- Azure subscription with `Contributor` rights
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd devops/acr-premium/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add or remove `geo_replication_locations` to control replica count
- Set `admin_enabled = true` for legacy tooling (not recommended)
- Add private endpoint resources for network isolation

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-containerregistry-registry 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerregistry-registry/azurerm/0.9.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/acr-premium/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-registry/registry 0.13.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-registry/registry/0.13.3/avm/res/container-registry/registry). The registry keeps ARM audience authentication and export enabled, with untagged-manifest retention disabled. The custom case removes all replicas.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2, northeurope, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.00 | $152.08 | $1,824.93 |
| Including example usage | $5.45 | $165.88 | $1,990.53 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
