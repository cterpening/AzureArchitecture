# AKS Microservices with Istio Service Mesh

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Deploys an Azure Kubernetes Service (AKS) cluster configured for microservices workloads using **Istio** as the managed service mesh (AKS OSM add-on). The pattern provides mTLS between services, traffic management, observability, and a zone-redundant cluster with Azure CNI Overlay + Cilium network policy.

**Source**: [AKS microservices architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices)

**Category**: compute

**Status**: Implemented ✅

---

## Architecture

```
Internet → (optional Istio Ingress Gateway)
               │
     ┌─────────────────────────────────────────┐
     │  AKS Cluster (zone-redundant 1+2+3)     │
     │  ┌──────────┐  ┌──────────┐             │
     │  │ System   │  │ User     │             │
     │  │ NodePool │  │ NodePool │             │
     │  └──────────┘  └──────────┘             │
     │  Network: Azure CNI Overlay + Cilium     │
     │  Service Mesh: Istio (managed add-on)    │
     │  ┌────────────────────────────────────┐ │
     │  │ Microservice A ←mTLS→ Service B   │ │
     │  │ Microservice B ←mTLS→ Service C   │ │
     │  └────────────────────────────────────┘ │
     └─────────────────────────────────────────┘
           │              │           │
         ACR            Key Vault   Log Analytics
```

### Core Components

- **AKS (Istio add-on)**: Managed Istio service mesh with mTLS, traffic policies, and ingress gateway
- **Azure CNI Overlay + Cilium**: Scalable pod networking with eBPF-based network policy
- **ACR Premium**: Private container registry with geo-replication capability
- **Key Vault Secrets Provider**: CSI driver for secret injection into pods
- **Log Analytics + Container Insights**: Full observability for nodes, pods, and mesh traffic
- **User-Assigned Managed Identity**: No stored credentials; RBAC-bound to ACR and Key Vault

### Key Design Decisions

- Istio managed add-on (not Helm-installed) for Microsoft-supported lifecycle management
- Azure CNI Overlay reduces IP exhaustion vs. standard Azure CNI
- Cilium replaces kube-proxy for eBPF-accelerated network policy
- System node pool isolated with `CriticalAddonsOnly` taint; user workloads on dedicated pool
- OIDC + Workload Identity enabled for pod-level Azure RBAC

---

## Deployed Resources

| Resource | Type | Purpose |
|----------|------|---------|
| AKS Cluster | `Microsoft.ContainerService/managedClusters` | Kubernetes control plane + node pools |
| System Node Pool | AKS node pool | System/add-on pods only |
| User Node Pool | AKS node pool | Application microservice workloads |
| ACR Premium | `Microsoft.ContainerRegistry/registries` | Private image registry |
| Virtual Network | `Microsoft.Network/virtualNetworks` | Isolated network for AKS |
| Node Subnet | Subnet | VM NIC addresses |
| Pod Subnet | Subnet | Pod IP addresses (Azure CNI Overlay) |
| NSG | `Microsoft.Network/networkSecurityGroups` | Node subnet ingress control |
| Key Vault | `Microsoft.KeyVault/vaults` | Secrets for pod CSI injection |
| Log Analytics | `Microsoft.OperationalInsights/workspaces` | Cluster + mesh observability |
| User-Assigned Identity | `Microsoft.ManagedIdentity/userAssignedIdentities` | AKS control plane identity |

---

## Prerequisites

- Azure subscription with Contributor + User Access Administrator roles
- Azure CLI >= 2.50 with `aks-preview` extension for Istio features
- Terraform >= 1.0 or Bicep CLI
- `kubectl` configured after deployment

---

## Deployment

### Using Terraform

```bash
cd compute/aks-microservices-service-mesh
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform plan
terraform -chdir=terraform apply
# Get kubeconfig
az aks get-credentials --resource-group <rg> --name <aks-name>
```

### Using Bicep

```bash
az group create --name rg-aksmesh-prod --location eastus
az deployment group create \
  --resource-group rg-aksmesh-prod \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.example.json
```

---

## Configuration

| Variable | Description | Default |
|----------|-------------|---------|
| `kubernetes_version` | AKS version | Regional default |
| `service_mesh_mode` | `Istio` or `None` | `Istio` |
| `enable_ingress_gateway` | External Istio ingress | `true` |
| `enable_auto_scaling` | Cluster autoscaler | `true` |
| `system_node_vm_sku` | System node SKU | `Standard_D4s_v3` |
| `user_node_vm_sku` | User node SKU | `Standard_D4s_v3` |

---

## Security Considerations

- **Identity**: User-assigned managed identity; OIDC + Workload Identity for pod RBAC
- **Network**: Azure CNI Overlay; Cilium network policy; NSG on node subnet
- **Secrets**: Key Vault CSI driver with rotation; no hardcoded credentials
- **Mesh**: Istio mTLS enforced between all sidecar-injected services

### CAF Compliance

| Pillar | Score | Notes |
|--------|-------|-------|
| Security | 90% | mTLS, workload identity, Key Vault CSI |
| Reliability | 85% | Zone-redundant, autoscaler, auto-upgrade |
| Operational Excellence | 85% | Container Insights, diagnostic settings |
| Performance Efficiency | 80% | Cilium eBPF, overlay CNI, autoscaler |
| Cost Optimization | 75% | Autoscaler; consider spot for user pool |

---

## Known Gaps

- [ ] Spot node pool not configured (add for cost reduction in non-critical workloads)
- [ ] No ingress TLS certificate automation (integrate cert-manager + Let's Encrypt)
- [ ] No GitOps (Flux v2) configuration — add for declarative workload deployment
- [ ] No private cluster (add `private_cluster_enabled = true` for production isolation)

---

## References

- [AKS microservices reference architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices)
- [Istio service mesh add-on for AKS](https://learn.microsoft.com/en-us/azure/aks/istio-about)
- [Azure CNI Overlay](https://learn.microsoft.com/en-us/azure/aks/azure-cni-overlay)
- [Workload Identity on AKS](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview)

## Terraform Kubernetes version

Fresh clusters use the AKS recommended version for their region. To keep an explicit version on an existing cluster, set `kubernetes_version` to its supported version and review the plan before upgrading. [AKS version support](https://learn.microsoft.com/en-us/azure/aks/supported-kubernetes-versions)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-containerservice-managedcluster 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerservice-managedcluster/azurerm/0.9.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/aks-microservices-service-mesh/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-service/managed-cluster 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-service/managed-cluster/0.15.0/avm/res/container-service/managed-cluster). The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. AKS keeps its declared node pools with manual provisioning. Review the cluster and pool plans for replacement. For Istio, set `istio_revisions` to the revision already running or choose a supported revision from `az aks mesh get-revisions --location <region>`. Supply two revisions only for a canary upgrade. The mock tests plan the cluster and workspace in isolation from the Azure-assigned kubelet identity. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $10.88 | $331.01 | $3,972.15 |
| Including example usage | $11.26 | $342.54 | $4,110.51 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
