# Architecture — Pattern #101: Azure CycleCloud HPC on Azure

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-<project>-<suffix>                              │
│  (CycleCloud VM has Contributor role on this RG)                    │
│                                                                     │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  Virtual Network: vnet-<project>-<suffix>  10.0.0.0/16        │   │
│  │                                                               │   │
│  │  ┌────────────────────────────────┐                           │   │
│  │  │  snet-cyclecloud  10.0.0.0/24  │                           │   │
│  │  │                                │                           │   │
│  │  │  ┌─────────────────────────┐   │                           │   │
│  │  │  │  NIC: nic-cyclecloud-*   │   │                           │   │
│  │  │  │  Private IP (Dynamic)    │   │                           │   │
│  │  │  └──────────┬──────────────┘   │                           │   │
│  │  │             │                  │                           │   │
│  │  │  ┌──────────▼──────────────┐   │                           │   │
│  │  │  │  VM: vm-cyclecloud-*     │   │                           │   │
│  │  │  │  CycleCloud 8 Gen2       │   │◄── SSH (key-based only)  │   │
│  │  │  │  Standard_D4s_v3         │   │                           │   │
│  │  │  │  Premium LRS OS disk     │   │                           │   │
│  │  │  │  Identity: SystemAssigned│   │                           │   │
│  │  │  └──────────────────────────┘   │                           │   │
│  │  └────────────────────────────────┘                           │   │
│  │                                                               │   │
│  │  ┌──────────────────────────────────────────────────────┐    │   │
│  │  │  snet-hpc-nodes  10.0.1.0/24                          │    │   │
│  │  │                                                       │    │   │
│  │  │  HPC Compute Nodes (provisioned by CycleCloud)        │    │   │
│  │  │  ┌──────────┐  ┌──────────┐  ┌──────────┐            │    │   │
│  │  │  │  Node 1   │  │  Node 2   │  │  Node N   │  ...      │    │   │
│  │  │  │ HB/HC/HX │  │ HB/HC/HX │  │ HB/HC/HX │            │    │   │
│  │  │  └──────────┘  └──────────┘  └──────────┘            │    │   │
│  │  └──────────────────────────────────────────────────────┘    │   │
│  └──────────────────────────────────────────────────────────────┘   │
│                                                                     │
│  ┌──────────────────────────┐   ┌──────────────────────────────┐   │
│  │  Storage Account          │   │  Log Analytics Workspace      │   │
│  │  st<project><suffix>      │   │  log-<project>-<suffix>       │   │
│  │  Standard LRS              │   │  StorageRead, StorageWrite,  │   │
│  │  cyclecloud-locker         │   │  AllMetrics                  │   │
│  │  (software repository)     │   └──────────────────────────────┘   │
│  └──────────────────────────┘                                       │
└─────────────────────────────────────────────────────────────────────┘

CycleCloud UI (HTTPS :8080 or :443) ──► SSH tunnel from operator workstation
```

## Component Roles

### CycleCloud Server VM (`vm-cyclecloud-*`)
- Runs the Azure CycleCloud 8 application server (Gen2 Marketplace image)
- Provides a web UI and REST API for cluster definition, job submission, and auto-scaling
- **`Standard_D4s_v3`**: 4 vCPU, 16 GB RAM — adequate for managing up to ~1,000 nodes
- **Contributor MSI**: CycleCloud uses ARM calls to provision/deallocate compute node VMs
- **Premium LRS OS disk**: Ensures reliability for the long-running management server

### Subnets

| Subnet | CIDR | Purpose |
|---|---|---|
| `snet-cyclecloud` | `10.0.0.0/24` | CycleCloud server only |
| `snet-hpc-nodes` | `10.0.1.0/24` | Auto-scaled HPC compute nodes |

### CycleCloud Locker (Storage)
- `cyclecloud-locker` blob container acts as the **CycleCloud locker** — a package repository
- CycleCloud uploads cluster software (SLURM, scheduler agents, job scripts) here
- Compute nodes download from this container at startup

### Role Assignment (Contributor on RG)
- Scoped to this resource group only — not subscription-wide
- Enables CycleCloud to: create VMs, NICs, disks, scale sets; attach managed disks; read/write storage
- Standard CycleCloud deployment requirement per Microsoft documentation

### Log Analytics (Storage Diagnostics)
- `StorageRead` / `StorageWrite` tracks locker access patterns
- `AllMetrics` monitors storage throughput and latency during burst node starts

## HPC Cluster Lifecycle

```
Operator submits job (SLURM / PBS / LSF)
        │
        ▼
CycleCloud autoscaler evaluates queue depth
        │
        ▼
CycleCloud calls ARM API (via Contributor MSI)
        │
        ▼
New VMs provisioned in snet-hpc-nodes
        │
        ├── VM downloads software from cyclecloud-locker
        ├── VM joins HPC scheduler
        └── Job executes
        │
        ▼
Job completes → VMs deallocated (cost savings)
```

## Supported HPC Schedulers (CycleCloud Built-in Templates)

| Scheduler | Template Name | Notes |
|---|---|---|
| SLURM | `slurm` | Most popular; recommended default |
| PBS Professional | `pbspro` | Common in CFD/FEA workflows |
| LSF | `lsf` | IBM workload scheduler |
| Grid Engine | `sge` | Legacy HPC environments |
| OpenPBS | `openpbs` | Open-source PBS fork |

## VM Size Recommendations

| Workload | Recommended Node Size |
|---|---|
| MPI tightly coupled (CFD) | HB-series (HBv3, HBv4) — high-bandwidth memory |
| GPU ML training | ND-series (NDv4, NDH100) |
| General batch | HC44rs, HBv2 |
| Moderate compute | Standard_F32s_v2 |

## Security Controls

| Control | Implementation |
|---|---|
| Authentication | SSH key-based only (password disabled) |
| Network isolation | Private IP only, no public IP by default |
| Identity | System-assigned MSI (Contributor scoped to RG) |
| Secret handling | `ssh_public_key` marked sensitive in Terraform |
| Storage | Private access, TLS 1.2 minimum |

## Design Decisions

1. **Contributor on resource group** (not subscription): narrowest scope that satisfies CycleCloud requirements. For stricter environments, use a custom role excluding `Microsoft.Authorization/*/write`.
2. **CycleCloud 8 Gen2** image: Generation 2 VM required for Trusted Launch and premium storage on newer VM series (HBv3, HBv4).
3. **Standard LRS for locker**: Single-region redundancy sufficient — locker content is reproducible (package downloads). GRS adds cost without reliability benefit.
4. **No public IP on CycleCloud VM**: Access via SSH tunnel or Azure Bastion — reduces attack surface for the privileged management plane.
5. **Dual subnet design**: Separation prevents HPC node broadcast traffic from impacting the CycleCloud management plane network.
