# Mission-Critical Baseline (Web Tier)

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
terraform init
terraform plan -var="environment=prod" -var="owner=sre-team"
terraform apply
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
