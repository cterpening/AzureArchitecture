# Architecture — Azure Stack HCI

## HCI Architecture

```
On-Premises Data Centre
┌─────────────────────────────────────────────────────────┐
│  Azure Stack HCI Cluster                                │
│  hci-<project>-<env>                                    │
│                                                         │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │  HCI Node 1  │  │  HCI Node 2  │  │  HCI Node 3  │  │
│  │  (validated  │  │  (validated  │  │  (validated  │  │
│  │   hardware)  │  │   hardware)  │  │   hardware)  │  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
│           Hyper-V + Storage Spaces Direct               │
└──────────────────────┬──────────────────────────────────┘
                       │ Azure Arc (HTTPS outbound)
                       ▼
          ┌────────────────────────────┐
          │  Azure (ARM)               │
          │  Stack HCI Cluster Object  │
          │  - Billing                 │
          │  - Monitoring              │
          │  - Policy assignment       │
          │  - AKS on HCI (optional)   │
          └────────────────────────────┘
```

## Management Plane Integration

| Capability | Mechanism |
|---|---|
| Cluster management | Windows Admin Center (WAC) |
| Azure billing | Azure Arc meter per physical core |
| Monitoring | Azure Monitor agent → Log Analytics |
| Updates | Azure Update Manager |
| VM workloads | Hyper-V / Arc VM management |
| Containers | AKS on Azure Stack HCI |

## Workloads Supported

- Virtual machines (Hyper-V)
- AKS on Azure Stack HCI (Kubernetes)
- Azure Virtual Desktop on HCI
- Azure Arc-enabled Data Services

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
