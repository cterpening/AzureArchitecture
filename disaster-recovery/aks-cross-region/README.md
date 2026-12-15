# Cross-Region AKS Disaster Recovery

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Pattern #267** | Category: `disaster-recovery` | CAF-compliant

## Overview

Cross-region disaster recovery for AKS workloads using an active-passive topology: a primary AKS cluster in `eastus2` (Terraform) or `eastus` (Bicep) and a secondary cluster in `westus2`. Azure Container Registry Premium with geo-replication ensures images are available in both regions. Azure Traffic Manager provides DNS-level failover after both application ingress hostnames are configured.

## Architecture

```
Users → Traffic Manager (Priority routing, health probes)
              ↓ (primary healthy → route to primary)
       Primary AKS (eastus)          Secondary AKS (westus2)
       zone-redundant                zone-redundant
       Priority: 1 (active)          Priority: 2 (standby)
              ↓
       ACR Premium (geo-replicated: eastus + westus2)
              ↓
       Log Analytics (global diagnostics)
```

## Source

[AKS multi-region deployment](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/aks-multi-region)

[Blue-green deployment of AKS clusters](https://learn.microsoft.com/en-us/azure/architecture/guide/aks/blue-green-deployment-for-aks)

The optional private blue-green variant adds independent cluster versions and a health-gated DNS switch between two application ingresses. See the [deployment and rollback runbook](BLUE_GREEN.md).

## Resources Deployed

| Resource | Name Pattern | Notes |
|----------|-------------|-------|
| Resource Group (Primary) | `rg-aks-cross-region-dev` | Terraform primary region (default eastus2) |
| Resource Group (Secondary) | `rg-aks-cross-region-secondary-dev` | Terraform secondary region (default westus2) |
| Container Registry | `acraksdradev` | Premium, geo-replicated to secondary |
| User-Assigned Identity | `uid-aks-dr-dev` | Shared across clusters |
| AKS (Primary) | `aks-aks-dr-primary-dev` | 3-node, zone-redundant |
| AKS (Secondary) | `aks-aks-dr-secondary-dev` | 3-node, zone-redundant |
| Traffic Manager | `tm-aks-dr-dev` | Priority routing |
| Log Analytics | `law-aks-dr-dev` | 90-day retention |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Internal)
- ✅ Managed identity: UserAssigned on both AKS clusters, SystemAssigned on ACR
- ✅ Diagnostic settings: ACR, both AKS clusters, Traffic Manager → Log Analytics
- ✅ CAF naming convention: prefix-workload-region-environment

## Usage

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="environment=prod" -var="owner=sre-team"
terraform -chdir=terraform apply
```

## Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `location` | `eastus2` | Primary Azure region |
| `location_secondary` | `westus2` | Secondary Azure region |
| `environment` | `dev` | Environment tag |
| `workload` | `aks-dr` | Workload name |
| `owner` | `platform-team` | Owner tag |
| `cost_center` | `CC-001` | Cost center tag |

## Notes

- ACR Premium required for geo-replication; each replica pulls from the nearest ACR endpoint
- When regional application ingress hostnames are supplied, Traffic Manager assigns priority 1 to the primary endpoint and 2 to the secondary.
- RTO depends on pod startup time in secondary cluster — consider pre-warming pods to reduce RTO
- For zero-RPO, pair with Cosmos DB multi-region writes or Azure SQL active geo-replication

## Bicep deployment and existing estates

The resource-group-scoped Bicep template deploys the same foundation as earlier versions by default. Set `deployClusters=true` to add the two regional AKS clusters, three Linux system nodes per region, cluster diagnostics and registry pull grants. The checked-in Bicep parameter sample selects this billable configuration. Both clusters are in the target resource group, with separate regional compute and AKS-managed node resource groups. Choose two distinct regions with capacity for the selected size and zones. `systemNodeSize`, `systemNodeCount` and `systemPoolZones` configure both pools. AKS chooses a supported regional Kubernetes version at creation when the optional per-cluster pins are omitted.

Each kubelet receives pull access to the shared registry. Both templates select AcrPull for a legacy role-based registry and Container Registry Repository Reader for an ABAC-enabled registry. The deploying principal needs role assignment write access to the registry. Existing estates that already granted an equivalent role should reconcile that assignment before deploying. [AKS registry integration](https://learn.microsoft.com/azure/aks/cluster-container-registry-integration)

Deploy the application and its HTTPS `/health` endpoint in each cluster first. Then supply `ingressTargets` (Bicep) or `ingress_targets` (Terraform) as an object with the two public application hostnames in `primary` and `secondary`. Traffic Manager probes those endpoints and answers DNS queries by priority. Point the application's DNS name to the Traffic Manager name and configure TLS on both ingress endpoints. Deploy workloads separately using your application pipeline or the optional blue-green overlays. Persistent data replication and an Azure Front Door edge require additional infrastructure. [AKS multi-region architecture](https://learn.microsoft.com/azure/architecture/reference-architectures/containers/aks-multi-region) and [Traffic Manager endpoint monitoring](https://learn.microsoft.com/azure/traffic-manager/traffic-manager-monitoring)

## Terraform resource group migration

Earlier versions of this starter assigned both regional resource groups the same subscription-wide name. The primary name and Terraform addresses are preserved. The default secondary name is now `rg-aks-cross-region-secondary-<environment>`. Set `secondary_resource_group_name` when an existing estate already uses a distinct secondary group name, and import that group at `azurerm_resource_group.secondary` if needed.

Before upgrading a partially applied stack, back up the state and compare the Azure IDs reported by `terraform -chdir=terraform state show azurerm_resource_group.primary` and `terraform -chdir=terraform state show azurerm_resource_group.secondary`. If both addresses track the same Azure group, keep the primary address and detach the duplicate secondary state entry using `terraform -chdir=terraform state rm azurerm_resource_group.secondary`. This state operation leaves the Azure group intact. Review the next plan for creation of the distinct secondary group. Moving a cluster out of the original group through Terraform can require replacement. Migrate its application and data before that replacement and verify the primary group is retained.

The normal Terraform suite tests both region names, explicit overrides, opt-out and Traffic Manager priorities. `python terraform/tests/check_registry_access.py --terraform <executable> --plugin-dir <offline-provider-mirror>` checks both registry authorization modes and both kubelet principals against synthetic ARM responses.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 10 mock plans run locally. The workload uses [avm-res-network-trafficmanagerprofile 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-network-trafficmanagerprofile/azurerm/0.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py disaster-recovery/aks-cross-region/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/trafficmanagerprofile 0.4.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/trafficmanagerprofile/0.4.0/avm/res/network/trafficmanagerprofile). The module enables the profile, leaves Traffic View disabled and sets the maximum number of returned answers to one unless the original profile supplies other values.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $32.42 | $986.14 | $11,833.74 |
| Including example usage | $32.87 | $999.94 | $11,999.34 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
