# Architecture — Azure VMware Solution (AVS)

## AVS Components

| Component | Description |
|---|---|
| vCenter Server | VM and cluster management |
| ESXi Hosts | AV36 bare-metal compute nodes |
| vSAN | Distributed storage across hosts |
| NSX-T | Software-defined networking, micro-segmentation |
| HCX | Live workload migration from on-premises |

## Connectivity Diagram

```
On-Premises VMware
        │
        │ ExpressRoute (Global Reach)
        ▼
┌─────────────────────────────────────────┐
│  Azure VMware Solution Private Cloud   │
│  avs-<project>-<env>                   │
│                                         │
│  ┌─────────┐  ┌─────────┐  ┌─────────┐ │
│  │ ESXi 1  │  │ ESXi 2  │  │ ESXi 3  │ │
│  │ AV36    │  │ AV36    │  │ AV36    │ │
│  └─────────┘  └─────────┘  └─────────┘ │
│         vCenter + vSAN + NSX-T          │
└──────────────────┬──────────────────────┘
                   │ ExpressRoute Authorization
                   ▼
            Azure Virtual Network
            (native Azure services)
```

## Network Planning

| CIDR | Purpose |
|---|---|
| `/22` (management) | vCenter, NSX-T, ESXi management |
| Customer-defined | VM workload segments via NSX-T |
| ExpressRoute GW subnet | /27 minimum |

## Migration Path with HCX

1. Deploy HCX on-premises appliance
2. Create HCX Site Pairing with AVS private cloud
3. Configure Network Extension (L2 stretch)
4. Use vMotion or bulk migration

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
