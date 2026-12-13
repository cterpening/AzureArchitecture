# Mission-Critical Baseline (Web Tier)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Pattern #264** | Category: `reliability` | CAF-compliant

## Overview

Mission-critical web application baseline implementing active-active multi-region deployment. Uses Azure Front Door Premium for global routing and WAF, AKS with Availability Zones in two regions, and Cosmos DB with multi-region writes (active-active replication).

## Architecture

```
Users → Azure Front Door Premium (global, WAF)
              ↓ (health-probe-based routing)
    ┌─────────┴──────────┐
Primary Region       Secondary Region
 AKS + Zone Redundant    AKS + Zone Redundant
 (eastus)               (westus2)
    └─────────┬──────────┘
              ↓
    Cosmos DB (active-active multi-write)
    BoundedStaleness, Zone-Redundant in both regions
```

## Source

[Mission-critical baseline architecture with AKS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro)

## Resources Deployed

| Resource | Name Pattern | Notes |
|----------|-------------|-------|
| Resource Group (Primary) | `rg-mc-web-primary-dev` | eastus |
| Resource Group (Secondary) | `rg-mc-web-secondary-dev` | westus2 |
| Azure Front Door Premium | `afd-mc-web-dev` | Global, WAF-enabled |
| AKS (Primary) | `aks-mc-web-primary-dev` | 3-node, zone-redundant (1,2,3) |
| AKS (Secondary) | `aks-mc-web-secondary-dev` | 3-node, zone-redundant (1,2,3) |
| User-Assigned Identity | `uid-mc-web-dev` | Shared across regions |
| Cosmos DB | `cosmos-mc-web-dev` | Multi-write, BoundedStaleness, zone-redundant |
| Log Analytics | `law-mc-web-dev` | 90-day retention |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Internal)
- ✅ Managed identity: UserAssigned on AKS clusters, SystemAssigned on Cosmos DB
- ✅ Diagnostic settings: Front Door, both AKS clusters, Cosmos DB → Log Analytics
- ✅ CAF naming convention: prefix-workload-region-environment

## Usage

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="environment=prod" -var="owner=sre-team"
terraform -chdir=terraform apply
```

## Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `location` | `eastus` | Primary Azure region |
| `location_secondary` | `westus2` | Secondary Azure region |
| `environment` | `dev` | Environment tag |
| `workload` | `mc-web` | Workload name |
| `owner` | `platform-team` | Owner tag |
| `cost_center` | `CC-001` | Cost center tag |

## Notes

- Front Door Premium required for Private Link integration with origins in production
- AKS clusters use `Standard_D4s_v3` nodes — production should size appropriately per workload
- Cosmos DB BoundedStaleness (10s, 200 stale prefixes) provides near-consistent reads with active-active writes

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-containerservice-managedcluster 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerservice-managedcluster/azurerm/0.9.0). After initialization, run `python scripts/avm_terraform_plans.py reliability/mission-critical-web/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py reliability/mission-critical-web/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cdn/profile 0.20.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cdn/profile/0.20.0/avm/res/cdn/profile). Front Door waits 60 seconds for the origin response when the starter omits the timeout.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $38.50 | $1,170.96 | $14,051.52 |
| Including example usage | $38.98 | $1,185.76 | $14,229.06 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
