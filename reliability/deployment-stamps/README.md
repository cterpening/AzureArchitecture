# Deployment Stamps Pattern

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Pattern #265** | Category: `reliability` | CAF-compliant

## Overview

Implements the Deployment Stamps cloud design pattern: multiple independent, identically-configured units (stamps) of application infrastructure, each serving a subset of traffic. Azure Traffic Manager routes across stamps using weighted routing with health-probe-based failover.

## Architecture

```
Users → Traffic Manager (Weighted routing, HTTPS health probes)
              ↓
    ┌─────────┴──────────┐
  Stamp 01             Stamp 02
  App Service P1v3     App Service P1v3
  (SystemAssigned MSI) (SystemAssigned MSI)
    └────────────────────┘
              ↓
  Shared: Log Analytics (diagnostics from all stamps)
```

## Source

[Deployment stamps pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/deployment-stamp)

## Resources Deployed

| Resource | Name Pattern | Notes |
|----------|-------------|-------|
| Resource Group (global) | `rg-deploy-stamp-global-dev` | Traffic Manager + Log Analytics |
| Resource Group (per stamp) | `rg-deploy-stamp-stampNN-dev` | One per stamp |
| Traffic Manager Profile | `tm-deploy-stamp-dev` | Weighted routing, HTTPS health probes |
| App Service Plan (per stamp) | `asp-deploy-stamp-stampNN-dev` | Linux P1v3 |
| Linux Web App (per stamp) | `app-deploy-stamp-stampNN-dev` | SystemAssigned MSI, HTTPS-only |
| Log Analytics | `law-deploy-stamp-dev` | 30-day retention, collects all stamps |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Internal)
- ✅ Managed identity: SystemAssigned on each Web App stamp
- ✅ Diagnostic settings: Traffic Manager, all Web App stamps → Log Analytics
- ✅ CAF naming convention: prefix-workload-stampNN-environment

## Usage

```bash
terraform -chdir=terraform init
# Deploy 2 stamps (default)
terraform -chdir=terraform plan -var="environment=prod" -var="stamp_count=2"
# Scale to 4 stamps
terraform -chdir=terraform plan -var="stamp_count=4"
terraform -chdir=terraform apply
```

## Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `location` | `eastus` | Azure region |
| `environment` | `dev` | Environment tag |
| `workload` | `deploy-stamp` | Workload name |
| `stamp_count` | `2` | Number of stamps to deploy |
| `owner` | `platform-team` | Owner tag |
| `cost_center` | `CC-001` | Cost center tag |

## Notes

- `for_each` on stamps enables adding/removing stamps without destroying existing ones (index-based `count` would cause drift)
- Traffic Manager TTL is 30s — reduces failover time at the cost of DNS caching
- Each stamp is independently deployable and upgradeable (blue/green or canary per stamp)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-network-trafficmanagerprofile 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-network-trafficmanagerprofile/azurerm/0.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py reliability/deployment-stamps/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $7.44 | $226.30 | $2,715.60 |
| Including example usage | $7.89 | $240.10 | $2,881.20 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
