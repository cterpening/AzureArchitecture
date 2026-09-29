# Architecture — Azure Arc-enabled Data Services

## Overview

Azure Arc-enabled Data Services brings Azure database services — SQL Managed Instance and PostgreSQL — to any Kubernetes cluster, whether on-premises, other clouds, or edge. The Arc Data Controller is the management plane deployed as pods on the cluster, and Azure provides the control plane.

## Architecture Diagram

```
┌──────────────────────────────────────────────────────────┐
│  Azure (Control Plane)                                   │
│                                                          │
│  Resource Group: rg-arc-data-dev                         │
│  Log Analytics: log-arc-data-dev                         │
│  Arc Data Controller resource (ARM projection)           │
└─────────────────────┬────────────────────────────────────┘
                      │ Azure Arc (outbound HTTPS)
                      ▼
┌──────────────────────────────────────────────────────────┐
│  Kubernetes Cluster (on-prem / other cloud / edge)       │
│                                                          │
│  Namespace: arc                                          │
│  ┌────────────────────────────────────────────────────┐  │
│  │  Arc Data Controller (pods)                        │  │
│  │  - Control DB, Logservice, Metricsui, Grafana      │  │
│  └────────────────────────────────────────────────────┘  │
│                                                          │
│  ┌──────────────────┐  ┌──────────────────────────────┐  │
│  │  Arc SQL MI      │  │  Arc PostgreSQL Hyperscale   │  │
│  │  (pods + PVC)    │  │  (pods + PVC)                │  │
│  └──────────────────┘  └──────────────────────────────┘  │
└──────────────────────────────────────────────────────────┘
```

## Components

### Arc Data Controller
- Deployed as Kubernetes pods in the `arc` namespace
- Manages lifecycle of Arc SQL MI and Arc PostgreSQL instances
- Uploads metrics and logs to Azure Monitor / Log Analytics

### Arc SQL Managed Instance
- Near-100% SQL Server compatible managed database
- Runs inside Kubernetes — any storage class supported
- Automatic backups, HA, and point-in-time restore

### Arc PostgreSQL (Hyperscale)
- PostgreSQL with Citus extension for horizontal scale
- Runs as StatefulSet pods with persistent volume claims

### Connectivity Modes
| Mode | Description |
|---|---|
| Directly connected | Real-time sync with Azure; ARM fully manages instances |
| Indirectly connected | Periodic upload; some management features limited |

## Security Controls

| Control | Implementation |
|---|---|
| Telemetry | Azure Monitor + Log Analytics |
| Authentication | Kubernetes RBAC + SQL/PostgreSQL auth |
| Encryption | TLS for all connections; storage encryption at rest |
| Governance | Azure Policy via Arc |

## References

- [Azure Arc-enabled data services](https://learn.microsoft.com/en-us/azure/azure-arc/data/overview)
- [Arc Data Controller overview](https://learn.microsoft.com/en-us/azure/azure-arc/data/create-data-controller-indirect-cli)
- [Arc SQL Managed Instance](https://learn.microsoft.com/en-us/azure/azure-arc/data/managed-instance-overview)
