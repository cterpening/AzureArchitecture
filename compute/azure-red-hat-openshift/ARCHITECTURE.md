# Architecture — Azure Red Hat OpenShift (ARO)

## Overview

Azure Red Hat OpenShift (ARO) is a jointly managed service by Microsoft and Red Hat that runs OpenShift 4.x on Azure. It removes the operational burden of managing control-plane components while providing enterprise Kubernetes with OpenShift's developer tooling, operator framework, and Red Hat ecosystem.

## Architecture Diagram

```
┌────────────────────────────────────────────────────┐
│  Resource Group: rg-aro-dev                        │
│                                                    │
│  ┌──────────────────────────────────────────────┐  │
│  │  VNet: 10.0.0.0/16                            │  │
│  │                                              │  │
│  │  ┌─────────────────────┐                     │  │
│  │  │  snet-master /23    │                     │  │
│  │  │  [Master nodes x3]  │ ← Managed by ARO   │  │
│  │  └─────────────────────┘                     │  │
│  │                                              │  │
│  │  ┌─────────────────────┐                     │  │
│  │  │  snet-worker /23    │                     │  │
│  │  │  [Worker nodes x3]  │ ← Standard_D4s_v3  │  │
│  │  └─────────────────────┘                     │  │
│  └──────────────────────────────────────────────┘  │
│                                                    │
│  ARO Cluster: aro-aro-dev                          │
│  API Server:  Public                               │
│  Ingress:     Public                               │
└────────────────────────────────────────────────────┘
           │
           ▼
  Managed Resource Group (ARO-provisioned)
  [VMs, Load Balancers, Storage]
```

## Components

### ARO cluster

For a new cluster, select an installable release with `az aro get-versions --location <region> --output table` and pass it as the Bicep parameter `openShiftVersion`. Available releases vary by region. [Azure CLI version lookup](https://learn.microsoft.com/en-us/cli/azure/aro#az-aro-get-versions)

- 3 master nodes on `Standard_D8s_v3` in dedicated subnet
- Three initial workers on `Standard_D4s_v3` by default (128 GB disk). Set the initial worker count and VM size from the workload sizing plan.
- Microsoft and Red Hat operate the control plane. Schedule supported OpenShift releases using the [ARO update procedure](https://learn.microsoft.com/en-us/azure/openshift/howto-upgrade).

### Networking
- Pod CIDR: `10.128.0.0/14`
- Service CIDR: `172.30.0.0/16`
- Master subnet has `privateLinkServiceNetworkPolicies` disabled (required by ARO)
- `Microsoft.ContainerRegistry` service endpoint on both subnets

### API & Ingress
- API server: Public (accessible from internet)
- Ingress: Public (for Route-based workload exposure)

## Security Controls

| Control | Implementation |
|---|---|
| Network isolation | Dedicated VNet + subnets |
| Image access | ContainerRegistry service endpoint |
| Identity | Service principal for cluster bootstrap |
| Node OS | Red Hat Enterprise Linux CoreOS (RHCOS) |
| Update channel | Select a supported stable or EUS channel for the planned upgrade |

## References

- [Azure Red Hat OpenShift](https://learn.microsoft.com/en-us/azure/openshift/intro-openshift)
- [ARO networking concepts](https://learn.microsoft.com/en-us/azure/openshift/concepts-networking)
- [ARO supported versions](https://learn.microsoft.com/en-us/azure/openshift/support-lifecycle)
