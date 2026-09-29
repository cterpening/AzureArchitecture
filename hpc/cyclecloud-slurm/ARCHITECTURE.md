# Architecture — Azure CycleCloud + Slurm

## Overview

Azure CycleCloud is the HPC cluster manager for Azure, enabling autoscaling Slurm (and PBS/Grid Engine) clusters on demand. Users submit jobs to a persistent Slurm scheduler running on a headnode VM; CycleCloud dynamically provisions and terminates compute nodes based on queue depth, minimizing idle costs while maintaining throughput.

## Architecture Diagram

```
┌──────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-cyclecloud-slurm-dev                         │
│                                                                  │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  VNet: 10.0.0.0/16                                         │  │
│  │                                                            │  │
│  │  ┌──────────────────────────────────────────────────────┐  │  │
│  │  │  snet-hpc: 10.0.1.0/24                               │  │  │
│  │  │                                                      │  │  │
│  │  │  ┌────────────────────────────────────────────────┐  │  │  │
│  │  │  │  CycleCloud VM (vm-cyclecloud-dev)             │  │  │  │
│  │  │  │  Standard_D4s_v3 | Ubuntu 20.04                │  │  │  │
│  │  │  │  CycleCloud + Slurm Scheduler (slurmctld)      │  │  │  │
│  │  │  │  MSI: SystemAssigned                           │  │  │  │
│  │  │  └────────────────────────────────────────────────┘  │  │  │
│  │  │                                                      │  │  │
│  │  │  Auto-provisioned Compute Nodes (on job submit)       │  │  │
│  │  │  ┌────────────┐  ┌────────────┐  ┌────────────┐      │  │  │
│  │  │  │  HBv3-120  │  │  HBv3-120  │  │  (spot)    │      │  │  │
│  │  │  └────────────┘  └────────────┘  └────────────┘      │  │  │
│  │  └──────────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────────┘  │
│                                                                  │
│  Premium FileStorage: sthpcdev                                   │
│  Share: slurm-shared (100 GiB) ← /shared on all nodes           │
└──────────────────────────────────────────────────────────────────┘
```

## Components

### CycleCloud Scheduler VM
- Hosts CycleCloud server and Slurm `slurmctld` daemon
- `Standard_D4s_v3` — scheduler workload is CPU/memory bounded, not GPU
- System-assigned MSI allows CycleCloud to call Azure APIs for node provisioning

### Shared File System
- `Premium_FileStorage` account with Azure Files share (`slurm-shared`)
- Mounted as `/shared` on all nodes — job scripts, input data, output files
- 100 GiB default; expandable without downtime

### Compute Nodes (Auto-provisioned)
- CycleCloud provisions and terminates nodes as job queue fills/empties
- Supports on-demand, reserved, and Spot instances
- HBv3 (AMD EPYC, 120 cores, 200 Gb/s InfiniBand) recommended for MPI
- NDv4/NDv5 (A100 GPUs) for AI/ML training workloads

## Job Workflow

```
User → ssh to headnode → sbatch job.sh
               ↓
       slurmctld (queues job)
               ↓
       CycleCloud detects pending jobs
               ↓
       Provisions HBv3 nodes (2–5 min startup)
               ↓
       Slurm schedules job on provisioned nodes
               ↓
       Job completes → output to /shared
               ↓
       CycleCloud terminates idle nodes
```

## Security Controls

| Control | Implementation |
|---|---|
| Network isolation | Dedicated HPC subnet, no public IP on compute |
| Identity | System-assigned MSI on scheduler VM |
| Storage | HTTPS-only on Premium FileStorage |
| SSH access | Headnode behind bastion (extend pattern) |

## References

- [Azure CycleCloud overview](https://learn.microsoft.com/en-us/azure/cyclecloud/overview)
- [Slurm on CycleCloud](https://learn.microsoft.com/en-us/azure/cyclecloud/slurm)
- [HBv3 series](https://learn.microsoft.com/en-us/azure/virtual-machines/hbv3-series)
