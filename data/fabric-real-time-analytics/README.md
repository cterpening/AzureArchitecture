# Real-time Analytics with Microsoft Fabric

**Pattern #261** | Category: `data` | CAF-compliant

## Overview

Real-time analytics pipeline using Microsoft Fabric, Azure Event Hubs for streaming ingestion, and ADLS Gen2 as the OneLake landing zone. Microsoft Fabric unifies analytics workloads — Real-Time Intelligence, Data Engineering, and Data Science — under a single SaaS platform backed by OneLake.

## Architecture

```
Event Producers → Event Hubs (Standard, 4 partitions)
                       ↓
              Fabric Real-Time Intelligence
                       ↓
              OneLake (ADLS Gen2)
                       ↓
          Fabric Data Engineering / Power BI
```

## Source

[Real-time analytics with Microsoft Fabric](https://learn.microsoft.com/en-us/azure/architecture/data-guide/fabric/fabric-where-to-start)

## Resources Deployed

| Resource | Name Pattern | Notes |
|----------|-------------|-------|
| Resource Group | `rg-fabric-rta-dev` | |
| Event Hubs Namespace | `evhns-fabric-rta-dev` | Standard, 2 CU, SystemAssigned MSI |
| Event Hub | `evh-realtime` | 4 partitions, 1-day retention |
| ADLS Gen2 Storage | `stfabricdev` | HNS enabled, SystemAssigned MSI |
| Data Lake Gen2 FS | `onelake` | |
| Log Analytics Workspace | `law-fabric-rta-dev` | PerGB2018, 30-day retention |
| Fabric Capacity | `fabric-fabric-rta-dev` | F2 SKU via ARM template |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Confidential)
- ✅ Managed identity: Event Hubs Namespace (SystemAssigned), Storage Account (SystemAssigned)
- ✅ Diagnostic settings: Event Hubs Namespace → Log Analytics
- ✅ CAF naming convention: prefix-workload-environment

## Usage

```bash
terraform init
terraform plan -var="environment=prod" -var="owner=data-team"
terraform apply
```

## Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `location` | `eastus` | Azure region |
| `environment` | `dev` | Environment tag |
| `workload` | `fabric-rta` | Workload name |
| `owner` | `platform-team` | Owner tag |
| `cost_center` | `CC-001` | Cost center tag |

## Notes

- `Microsoft.Fabric/capacities` is not yet in the azurerm 3.x provider; deployed via `azurerm_resource_group_template_deployment` with ARM JSON
- F2 is the minimum Fabric capacity SKU; production workloads should use F64+
- Microsoft Fabric capacity requires a Fabric-enabled subscription
