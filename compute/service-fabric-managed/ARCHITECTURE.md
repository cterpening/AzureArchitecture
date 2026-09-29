# Architecture — Azure Service Fabric Managed Cluster

## Pattern #155

## Overview
Service Fabric Managed Cluster abstracts the complexity of managing Service Fabric infrastructure — VMs, NSGs, storage, and load balancers are all managed by the service. Applications deploy reliable stateful and stateless microservices with built-in health monitoring.

## Component Diagram
```
┌──────────────────────────────────────────────────────┐
│  Resource Group                                      │
│                                                      │
│  [ Service Fabric Managed Cluster (Basic) ]          │
│      Client port: 19000                              │
│      HTTP Gateway: 19080                             │
│          │                                           │
│          └─ Primary Node Type (3 nodes)              │
│               Standard_D2s_v3                        │
│               Windows Server 2022                    │
│               App ports: 20000-30000                 │
│               Data disk: 128 GB                      │
└──────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Managed cluster** eliminates manual management of cluster VMs and networking
- **Basic SKU** suitable for dev/test; Standard required for production with multiple node types
- **3 nodes** is the minimum for Basic SKU reliable cluster operation

## Security Controls
- Cluster admin credentials for initial setup; replace with certificate auth for production
- Load balancer exposes only port 443; other ports handled via Service Fabric communication

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
