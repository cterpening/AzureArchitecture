# Azure Kubernetes Fleet Manager

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #230 — Azure Kubernetes Fleet Manager for multi-cluster management and workload orchestration.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_kubernetes_fleet_manager` | AKS Fleet Manager hub |
| `azurerm_log_analytics_workspace` | Monitoring workspace |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.ContainerService/fleets.

**Terraform.** The original deploys Microsoft.ContainerService/fleets. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload. The published AKS cluster resource and single-cluster AKS patterns do not model a Fleet Manager or fleet membership.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
