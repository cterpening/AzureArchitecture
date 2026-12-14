# AKS Secure Baseline for PCI-DSS

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

For an independently scanned image release from a private quarantine registry to AKS, see [DevSecOps image scanning and admission](supply-chain/README.md).

## Overview

Deploys a hardened, **private** Azure Kubernetes Service cluster following the [AKS secure baseline](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/baseline-aks) pattern with additional PCI-DSS controls: private cluster API, egress-locked via Azure Firewall, no public container registry, Restricted data classification, and 90-day audit log retention.

**Source**: [AKS baseline architecture for PCI-DSS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-pci/aks-pci-intro)

**Category**: compute

**Status**: Implemented ✅

---

## Architecture

```
Internet
  │  (no inbound path to AKS API — private cluster)
  │
  └── Azure Firewall Standard (egress inspection)
            │ allowed FQDNs only
            ▼
     AKS Private Cluster (zone-redundant)
     ├── system nodepool (CriticalAddonsOnly taint)
     └── user nodepool
            │
     ACR Premium (public access disabled)
     Key Vault Premium (network deny)
     Log Analytics (90-day retention)
```

### Core Components

- **Private AKS Cluster**: API server not accessible from public internet
- **Azure Firewall Standard**: Egress control with AKS-required FQDN allow-list
- **UDR**: All node egress routed through Firewall (`outboundType = userDefinedRouting`)
- **ACR Premium**: `publicNetworkAccess = Disabled`; AKS pulls via private endpoint or trusted services
- **Key Vault Premium**: Network ACL deny-all; Azure services bypass for CSI driver
- **Azure Policy add-on**: Enforces pod security standards at admission
- **Image Cleaner**: Removes unused images every 48 hours
- **DataClassification = Restricted**: PCI cardholder data environment tagging

---

## Deployed Resources

| Resource | Type | Purpose |
|----------|------|---------|
| Private AKS Cluster | `Microsoft.ContainerService/managedClusters` | Kubernetes control plane |
| Azure Firewall | `Microsoft.Network/azureFirewalls` | Egress inspection and control |
| Firewall Policy | `Microsoft.Network/firewallPolicies` | AKS egress rules |
| Route Table | `Microsoft.Network/routeTables` | UDR forcing egress through Firewall |
| ACR Premium | `Microsoft.ContainerRegistry/registries` | Private image registry |
| Key Vault Premium | `Microsoft.KeyVault/vaults` | Secrets with network isolation |
| Log Analytics | `Microsoft.OperationalInsights/workspaces` | 90-day audit retention |
| User-Assigned Identity | `Microsoft.ManagedIdentity/userAssignedIdentities` | Cluster identity |

---

## Security Considerations

- **Identity**: User-assigned managed identity + OIDC Workload Identity
- **Network**: Private cluster, UDR egress via Firewall, Cilium network policy
- **Secrets**: Key Vault Premium, network deny, CSI rotation every 2 min
- **Compliance**: Azure Policy add-on, Image Cleaner, 90-day log retention (PCI requirement 10.7)

### CAF Compliance

| Pillar | Score | Notes |
|--------|-------|-------|
| Security | 95% | Private cluster, firewall egress, Key Vault network isolation |
| Reliability | 85% | Zone-redundant, private DNS, auto-upgrade |
| Operational Excellence | 90% | Full audit logging, diagnostic settings |
| Performance Efficiency | 75% | Autoscaler; spot nodes not configured |
| Cost Optimization | 65% | Firewall + Premium ACR add significant cost |

---

## Known Gaps

- [ ] Private endpoint for ACR (required for fully private pull path)
- [ ] Private DNS zone integration for API server private endpoint
- [ ] Spot node pool for non-critical workloads (cost reduction)
- [ ] Azure Defender for Containers not explicitly enabled

---

## References

- [AKS baseline for PCI-DSS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-pci/aks-pci-intro)
- [AKS secure baseline](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/baseline-aks)
- [AKS egress with Azure Firewall](https://learn.microsoft.com/en-us/azure/aks/limit-egress-traffic)

## Terraform Kubernetes version

Fresh clusters use the AKS recommended version for their region. To keep an explicit version on an existing cluster, set `kubernetes_version` to its supported version and review the plan before upgrading. [AKS version support](https://learn.microsoft.com/en-us/azure/aks/supported-kubernetes-versions)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-containerservice-managedcluster 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerservice-managedcluster/azurerm/0.9.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/aks-secure-baseline-pci/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-service/managed-cluster 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-service/managed-cluster/0.15.0/avm/res/container-service/managed-cluster). The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. AKS keeps its declared node pools with manual provisioning. Review the cluster and pool plans for replacement. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $50.34 | $1,531.13 | $18,373.59 |
| Including example usage | $50.72 | $1,542.66 | $18,511.95 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
