# Architecture — Azure VMware Solution (AVS)

## Overview

Azure VMware Solution (AVS) runs VMware vSphere, vSAN, and NSX-T as a first-party Azure service on dedicated bare-metal hardware. It enables lift-and-shift of VMware workloads to Azure without re-architecting, while providing native Azure management-plane integration.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────┐
│  Azure                                                  │
│                                                         │
│  Resource Group: rg-avs-dev                             │
│  ┌─────────────────────────────────────────────────┐   │
│  │  AVS Private Cloud: avs-avs-dev                 │   │
│  │  SKU: AV36 (36-core Intel bare-metal)           │   │
│  │  Management CIDR: 192.168.48.0/22               │   │
│  │  Internet: Disabled                             │   │
│  │                                                 │   │
│  │  ┌──────────────────────────────────────────┐  │   │
│  │  │  Management Cluster (3 hosts)            │  │   │
│  │  │  vSphere ESXi + vSAN + NSX-T             │  │   │
│  │  └──────────────────────────────────────────┘  │   │
│  └─────────────────────────────────────────────────┘   │
│                                                         │
│         │                                               │
│   ExpressRoute ◄──────────────────── On-premises        │
│         │                                               │
│   Azure VNet (customer-managed)                         │
└─────────────────────────────────────────────────────────┘
```

## Components

### AVS Private Cloud
- Full VMware SDDC stack: vSphere, vSAN, NSX-T
- Dedicated AV36 bare-metal hosts (not shared with other tenants)
- Managed vCenter Server and NSX-T Manager
- vSAN storage included — no separate storage needed

### Management Cluster
- Minimum 3 hosts required for vSAN stretched cluster resiliency
- Runs vCenter, NSX-T Manager, and HCX (if enabled)

### Networking
- `/22` management CIDR allocated at creation (cannot be changed)
- NSX-T provides workload network segments
- ExpressRoute integration for hybrid connectivity
- Internet disabled by default — controlled egress only

## Security Controls

| Control | Implementation |
|---|---|
| Network isolation | /22 management CIDR, NSX-T micro-segmentation |
| Internet access | Disabled (private egress) |
| Bare-metal isolation | Dedicated hosts — no hypervisor sharing |
| Azure RBAC | Role assignments on AVS resource |
| Monitoring | Azure Monitor integration via diagnostic settings |

## Prerequisites (Production)

1. Request AV36 quota: `az vmware quota request` or Azure Portal
2. Register `Microsoft.AVS` resource provider
3. Choose region with AVS availability (East US, West Europe, etc.)
4. Prepare non-overlapping /22 CIDR for management network

## References

- [Azure VMware Solution overview](https://learn.microsoft.com/en-us/azure/azure-vmware/introduction)
- [AVS networking concepts](https://learn.microsoft.com/en-us/azure/azure-vmware/concepts-networking)
- [AVS landing zone](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-vmware-solution-foundation-landing-zone)
