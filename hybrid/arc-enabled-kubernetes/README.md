# Pattern #105 — Azure Arc-Enabled Kubernetes

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

## Overview

The optional [adaptive dispatch app](adaptive-apps/) uses the same Radius workload with connected and edge journal recipes and can deliver its manifests through the Arc Flux extension.

Onboards an existing Kubernetes cluster (on-premises, edge, or other cloud) to **Azure Arc** and installs the **Flux GitOps extension** for declarative configuration management. Diagnostic settings stream audit and guard logs to Log Analytics.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Container for all resources |
| Log Analytics Workspace | `law-<project>-<suffix>` | Audit and metrics sink |
| Arc Kubernetes Cluster | `arc-k8s-<project>-<suffix>` | Azure projection of the cluster |
| Cluster Extension (Flux) | `flux-ext` | GitOps configuration operator |
| Diagnostic Setting | `diag-arc-<suffix>` | Audit logs + metrics to Log Analytics |

## Prerequisites

- An existing Kubernetes cluster reachable from the internet (or Azure Private Link)
- `az connectedk8s connect` requires `kubectl` and `helm` on the machine performing onboarding
- The **Arc agent** must be deployed to the cluster before this Terraform apply succeeds
- `agent_public_key_certificate` obtained from the Arc onboarding process

## Usage

### Terraform

```hcl
module "arc_kubernetes" {
  source                       = "./hybrid/arc-enabled-kubernetes/terraform"
  project_name                 = "myproject"
  environment                  = "prod"
  location                     = "eastus"
  agent_public_key_certificate = var.arc_agent_cert
  owner                        = "infra-team"
  cost_center                  = "CC-2001"
}
```

### Bicep

```bash
az deployment group create \
  --resource-group rg-myproject \
  --template-file bicep/main.bicep \
  --parameters projectName=myproject environment=prod location=eastus \
               agentPublicKeyCertificate=<base64cert> \
               owner=infra-team costCenter=CC-2001
```

## Inputs

| Variable | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name, max 14 chars |
| `environment` | string | — | Environment label |
| `location` | string | — | Azure region |
| `agent_public_key_certificate` | string | `""` | Base64 Arc agent public key |
| `log_retention_days` | number | `30` | Log retention in days |

## Outputs

| Output | Description |
|---|---|
| `arc_cluster_id` | Azure resource ID of the connected cluster |
| `arc_cluster_name` | Name of the Arc cluster |
| `log_analytics_workspace_id` | Workspace resource ID |

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py hybrid/arc-enabled-kubernetes/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/kubernetes-configuration/extension 0.4.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/kubernetes-configuration/extension/0.4.0/avm/res/kubernetes-configuration/extension).

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Kubernetes/connectedClusters, Microsoft.KubernetesConfiguration/extensions.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
