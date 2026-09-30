# Cross-Region AKS Disaster Recovery

**Pattern #267** | Category: `disaster-recovery` | CAF-compliant

## Overview

Cross-region disaster recovery for AKS workloads using an active-passive topology: a primary AKS cluster serving traffic in `eastus` and a secondary cluster in `westus2`. Azure Container Registry Premium with geo-replication ensures images are available in both regions. Azure Traffic Manager (Priority routing) provides DNS-level failover.

## Architecture

```
Users → Traffic Manager (Priority routing, health probes)
              ↓ (primary healthy → route to primary)
       Primary AKS (eastus)          Secondary AKS (westus2)
       zone-redundant                zone-redundant
       Priority: 1 (active)          Priority: 2 (standby)
              ↓
       ACR Premium (geo-replicated: eastus + westus2)
              ↓
       Log Analytics (global diagnostics)
```

## Source

[AKS multi-region deployment](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/aks-multi-region)

## Resources Deployed

| Resource | Name Pattern | Notes |
|----------|-------------|-------|
| Resource Group (Primary) | `rg-aks-dr-primary-dev` | eastus |
| Resource Group (Secondary) | `rg-aks-dr-secondary-dev` | westus2 |
| Container Registry | `acraksdradev` | Premium, geo-replicated to secondary |
| User-Assigned Identity | `uid-aks-dr-dev` | Shared across clusters |
| AKS (Primary) | `aks-aks-dr-primary-dev` | 3-node, zone-redundant |
| AKS (Secondary) | `aks-aks-dr-secondary-dev` | 3-node, zone-redundant |
| Traffic Manager | `tm-aks-dr-dev` | Priority routing |
| Log Analytics | `law-aks-dr-dev` | 90-day retention |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Internal)
- ✅ Managed identity: UserAssigned on both AKS clusters, SystemAssigned on ACR
- ✅ Diagnostic settings: ACR, both AKS clusters, Traffic Manager → Log Analytics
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
| `workload` | `aks-dr` | Workload name |
| `owner` | `platform-team` | Owner tag |
| `cost_center` | `CC-001` | Cost center tag |

## Notes

- ACR Premium required for geo-replication; each replica pulls from the nearest ACR endpoint
- Traffic Manager Priority routing: primary cluster gets priority 1 (active), secondary gets priority 2 (standby)
- RTO depends on pod startup time in secondary cluster — consider pre-warming pods to reduce RTO
- For zero-RPO, pair with Cosmos DB multi-region writes or Azure SQL active geo-replication
