# Deployment Stamps Pattern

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
terraform init
# Deploy 2 stamps (default)
terraform plan -var="environment=prod" -var="stamp_count=2"
# Scale to 4 stamps
terraform plan -var="stamp_count=4"
terraform apply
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
