# Architecture — Azure Orbital Ground Station

Historical example. Azure Orbital Ground Station retired in 2024. The spacecraft resources below describe an existing design. Azure no longer offers this deployment path. [Microsoft retirement notice](https://azure.microsoft.com/en-us/updates?id=Azure-Orbital-Ground-Station-Retirement)

## Pattern #156

## Overview
Azure Orbital is a fully managed ground station as a service. It enables satellite operators to downlink telemetry and command spacecraft using Microsoft's global network of ground stations, without building or maintaining physical infrastructure.

## Component Diagram
```
  LEO Satellite (ISS / custom)
          │ RF downlink
          ▼
  [ Azure Orbital Ground Station ]
          │ telemetry data
          ▼
  [ Azure Orbital Spacecraft Resource ]
  (NORAD ID + TLE + link config)
          │
          ▼
  [ Contact Profile → Scheduled Contact ]
          │
          ▼
  [ Event Hub / Blob → downstream processing ]
```

## Key Design Decisions
- **TLE (Two-Line Element)** defines the orbital parameters for pass prediction
- **S-band** is typical for telemetry/command; X-band for higher bandwidth imagery
- Spacecraft must be approved by Azure Orbital team before contacts can be scheduled

## Security Controls
- Spacecraft registration is scoped to the resource group
- Data from contacts flows through Azure VNet-integrated endpoints

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
