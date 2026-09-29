# Architecture — Azure Operator Nexus

## Overview

Azure Operator Nexus is a carrier-grade on-premises infrastructure platform for telecommunications workloads, managed through Azure's control plane. It combines Azure Arc-enabled bare-metal servers, a managed network fabric (BGP/EVPN), and storage appliances, allowing telcos to deploy 5G core, RAN, and edge network functions as cloud-native containerized applications.

## Architecture Diagram

```
┌──────────────────────────────────────────────────────────────────────┐
│  Azure (Control Plane)                                               │
│                                                                      │
│  Resource Group: rg-operator-nexus-dev                               │
│  Network Fabric Controller (NFC) ── ExpressRoute ─────────────────┐  │
│  Nexus Cluster resource (ARM projection)                           │  │
└──────────────────────────────────────────────────────────────────┬─┘  │
                                                                   │
                             ExpressRoute                          │
                                    │                              │
┌──────────────────────────────────────────────────────────────────▼──┐
│  On-Premises Telco Datacenter (Customer-managed rack)               │
│                                                                     │
│  ┌─────────────────────────────────────────────────────────────┐    │
│  │  Azure Operator Nexus Cluster                               │    │
│  │  Bare-metal servers (Arc-enabled)                           │    │
│  │  Network Fabric (BGP/EVPN leaf-spine)                       │    │
│  │  Storage Appliances (Pure/NetApp)                           │    │
│  │                                                             │    │
│  │  AKS Nexus (K8s on bare-metal)                             │    │
│  │  ┌────────────────────────────┐                            │    │
│  │  │  5G Core (SMF, UPF, AMF)   │                            │    │
│  │  │  RAN controller workloads  │                            │    │
│  │  └────────────────────────────┘                            │    │
│  └─────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────┘
```

## Components

### Network Fabric Controller (NFC)
- Azure-managed control plane for the on-premises network fabric
- Manages BGP/EVPN routing, VLAN configuration, and fabric lifecycle
- Connects to on-premises via ExpressRoute (infrastructure + workload circuits)

### Nexus Cluster
- Arc-enabled bare-metal servers provisioned and monitored via Azure
- Hosts AKS Nexus — Kubernetes distribution optimized for telco workloads
- Supports DPDK, SR-IOV, and NUMA-aware scheduling for network function performance

### Storage
- Pure Storage or Azure NetApp Files appliances for persistent workload volumes

## Use Cases

| Workload | Description |
|---|---|
| 5G SA Core | SMF, UPF, AMF, PCF containerized network functions |
| Open RAN | RIC (RAN Intelligence Controller) |
| Edge computing | MEC (Multi-access Edge Compute) |
| Network slicing | Dedicated slices for enterprise / IoT |

## Security Controls

| Control | Implementation |
|---|---|
| Identity | Azure Arc managed identity on servers |
| Network isolation | BGP/EVPN fabric with VRF separation |
| Access control | Azure RBAC + NFC managed policies |
| Monitoring | Azure Monitor + Container Insights |

## References

- [Azure Operator Nexus overview](https://learn.microsoft.com/en-us/azure/operator-nexus/overview)
- [Nexus Network Fabric](https://learn.microsoft.com/en-us/azure/operator-nexus/concepts-network-fabric)
- [Nexus Cluster](https://learn.microsoft.com/en-us/azure/operator-nexus/concepts-compute)
