# Azure Arc-enabled Kubernetes

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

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

## Terraform diagnostics

The ARM deployment returns the intended cluster name and creates no connected cluster. Configure cluster diagnostics after registration against the actual connected cluster ID. The starter's original workspace is always created. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py hybrid/arc-kubernetes/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/kubernetes/connected-cluster 0.3.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/kubernetes/connected-cluster/0.3.0/avm/res/kubernetes/connected-cluster). The Arc connected-cluster module sets the subscription's tenant, enables automatic agent upgrades, and leaves OIDC and workload identity disabled.

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Kubernetes/connectedClusters. The native ARM deployment is an output-only placeholder and deploys no resource of the named workload type.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
