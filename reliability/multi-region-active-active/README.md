# Multi-region Active-Active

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
terraform init -backend=false
terraform validate
terraform plan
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
