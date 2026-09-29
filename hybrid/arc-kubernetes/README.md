# Azure Arc-enabled Kubernetes

Pattern #173 — Extend Azure management plane to on-premises and multi-cloud Kubernetes clusters.

## Overview

Azure Arc-enabled Kubernetes lets you attach and configure Kubernetes clusters running anywhere — on-premises, other clouds, or at the edge. This pattern creates the Azure-side resource group and metadata; the actual cluster agent must be installed on the target cluster.

## Architecture

- **Arc Connected Cluster** — Azure representation of the external K8s cluster
- **Log Analytics Workspace** — Container insights and diagnostics
- **Azure Monitor** — Cluster health monitoring
- **GitOps** — Flux extension for configuration management

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |
| Log Analytics | `Microsoft.OperationalInsights/workspaces` | Metrics/logs |

## Registration (Post-Deploy)

```bash
# Install Arc agent on the target cluster
az connectedk8s connect \
  --name arc-k8s-arck8s-dev \
  --resource-group rg-arck8s-dev \
  --location eastus2
```

## References

- [Azure Arc-enabled Kubernetes overview](https://learn.microsoft.com/en-us/azure/azure-arc/kubernetes/overview)
- [Connect a cluster](https://learn.microsoft.com/en-us/azure/azure-arc/kubernetes/quickstart-connect-cluster)
