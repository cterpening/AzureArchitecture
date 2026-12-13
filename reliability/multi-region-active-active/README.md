# Multi-region Active-Active

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #242 — Deploy a global active-active architecture with Azure Front Door routing equal traffic to two App Service instances in different Azure regions.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` × 2 | Primary and secondary region containers |
| `azurerm_service_plan` × 2 | P1v3 App Service Plans in each region |
| `azurerm_linux_web_app` × 2 | App Service instances in each region |
| `azurerm_cdn_frontdoor_profile` | Global Front Door Standard profile |
| `azurerm_cdn_frontdoor_endpoint` | Public endpoint (*.z01.azurefd.net) |
| `azurerm_cdn_frontdoor_origin_group` | Origin group with health probe |
| `azurerm_cdn_frontdoor_origin` × 2 | Primary and secondary origins (equal weight=500) |
| `azurerm_cdn_frontdoor_route` | Default route: `/*` → HTTPS-only |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | multi-region-aa |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- Both origins have `priority = 1` and `weight = 500` → equal active-active distribution
- Front Door health probe checks `/health` every 30 seconds
- HTTPS redirect enforced on the route
- Database layer (Cosmos DB multi-write or SQL geo-replication) required for full active-active

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-web-site 0.25.1](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1). The workload runs on App Service with the original operating system, runtime and per-site settings. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py reliability/multi-region-active-active/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cdn/profile 0.20.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cdn/profile/0.20.0/avm/res/cdn/profile). Front Door waits 60 seconds for the origin response when the starter omits the timeout.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.59 | $261.30 | $3,135.60 |
| Including example usage | $9.00 | $273.74 | $3,284.82 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
