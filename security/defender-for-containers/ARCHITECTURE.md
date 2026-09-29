# Architecture — Azure Defender for Containers

## Overview

Microsoft Defender for Containers extends Defender for Cloud to Kubernetes workloads, providing vulnerability scanning of container images, runtime threat detection (CIS benchmarks), Kubernetes API audit monitoring, and integration with Microsoft Sentinel.

## Architecture Diagram

```
Subscription (Defender for Containers = Standard)
  └── AKS Cluster (aks-defender-containers-dev)
       ├── Defender DaemonSet (agent on every node)
       │    └── Runtime threat detection → Alerts
       └── OMS Agent → Log Analytics → Defender for Cloud
                              └── Security recommendations
```

## References
- [Defender for Containers](https://learn.microsoft.com/en-us/azure/defender-for-cloud/defender-for-containers-introduction)
