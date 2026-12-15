# Azure Kubernetes Fleet Manager

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Overview

Deploys an **Azure Kubernetes Fleet Manager** hub cluster used to orchestrate updates, workload placement, and configuration propagation across multiple AKS member clusters. The Fleet Manager acts as a control plane for multi-cluster Kubernetes operations without exposing application workloads directly.

## Architecture

```
Resource Group
├── AKS Fleet Manager (hub cluster with DNS prefix)
│   └── Fleet Members (0..n enrolled AKS clusters)
└── Log Analytics Workspace (hub control-plane logs and any advertised metric export)
```

## CAF Compliance

| Check | Status |
|-------|--------|
| Naming convention (fleet-, log-) | ✅ |
| All 6 mandatory tags | ✅ |
| Diagnostic settings → Log Analytics | ✅ |
| Hub cluster DNS prefix | ✅ |

## Usage

### Terraform

```hcl
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=myfleet"
terraform -chdir=terraform apply -var="project_name=myfleet" \
  -var='member_cluster_ids=["/subscriptions/.../resourceGroups/.../providers/Microsoft.ContainerService/managedClusters/aks1"]'
```

### Bicep

```bash
az group create --name rg-myfleet-dev --location eastus
az deployment group create \
  --resource-group rg-myfleet-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=myfleet
```

## Variables

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `project_name` | string | — | Project name (lowercase alphanumeric, max 12) |
| `environment` | string | `dev` | dev / staging / prod |
| `location` | string | `eastus` | Azure region |
| `member_cluster_ids` | list(string) | `[]` | AKS cluster resource IDs to enrol as members |
| `log_retention_days` | number | `30` | Log Analytics retention |
| `owner` | string | `Platform-Team` | Owner tag |
| `cost_center` | string | `Engineering` | Cost center tag |

## References

- [AKS Fleet Manager overview](https://learn.microsoft.com/en-us/azure/kubernetes-fleet/overview)
- [Multi-cluster workload placement](https://learn.microsoft.com/en-us/azure/kubernetes-fleet/concepts-fleet)
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings keep the metric categories selected at plan time through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.ContainerService/fleets.

**Terraform.** The original deploys Microsoft.ContainerService/fleets. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload. The published AKS cluster resource and single-cluster AKS patterns do not model a Fleet Manager or fleet membership.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $2.40 | $73.00 | $876.00 |
| Including example usage | $2.85 | $86.80 | $1,041.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
