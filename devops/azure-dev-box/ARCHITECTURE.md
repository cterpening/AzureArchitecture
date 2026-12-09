# Architecture — Azure Dev Box

Microsoft Dev Box retires September 18, 2028. This starter creates Dev Center and project scaffolding. Check subscription eligibility before provisioning a Dev Box pool and use Microsoft's Windows 365 migration guidance for existing developer workstations. [Microsoft retirement guide](https://learn.microsoft.com/en-us/azure/dev-box/dev-box-windows-365-announcement)

## Pattern #164

## Overview
Azure Dev Box delivers cloud-hosted, preconfigured developer workstations. Developers access a full Windows desktop via browser or RDP, with Dev Boxes managed centrally via Dev Centers and Projects.

## Component Diagram
```
┌────────────────────────────────────────────────────┐
│  Resource Group                                    │
│                                                    │
│  [ Dev Center ]                                    │
│      ├─ Dev Box Definitions (image + SKU)          │
│      └─ Network Connections                        │
│                                                    │
│          └─ [ Dev Center Project ]                 │
│                  ├─ Dev Box Pools                  │
│                  └─ Developer Access               │
└────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Dev Center** is the central governance plane for all Dev Box resources
- **Projects** map to development teams with configurable limits
- **Definitions and pools** are added after base infrastructure is deployed

## Security Controls
- System-assigned identity on Dev Center for managed operations
- RBAC: `DevCenter Dev Box User` grants developers pool access
- Network connections can attach Dev Boxes to corporate VNet

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
