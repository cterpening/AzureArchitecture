# Azure Container Storage

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #237 — Deploy an AKS cluster with Azure Container Storage extension (NVMe/SCSI-based persistent volumes for stateful workloads).

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_kubernetes_cluster` | AKS cluster (Standard_L8s_v3 — NVMe local disks) |
| ARM template deployment | Azure Container Storage Kubernetes extension |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | container-storage |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- `Standard_L8s_v3` provides local NVMe disks required by Azure Container Storage
- The native Terraform configuration sets AKS node provisioning to `Manual` for its three-node system pool. It installs the `microsoft.azurecontainerstorage` extension through an ARM template deployment.
- Supports storage pools: Ephemeral NVMe, Azure Disks, and Azure Elastic SAN
- Creates Kubernetes `StorageClass` objects for PVC provisioning

The native Terraform root defaults `oidc_issuer_enabled` to `false` to preserve its earlier configuration. When adopting a cluster with an enabled OIDC issuer, set `oidc_issuer_enabled = true` before planning. Disabling an enabled issuer forces cluster replacement. [AKS OIDC issuer behavior](https://learn.microsoft.com/azure/aks/use-oidc-issuer)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-containerservice-managedcluster 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerservice-managedcluster/azurerm/0.9.0). After initialization, run `python scripts/avm_terraform_plans.py storage/azure-container-storage/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py storage/azure-container-storage/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-service/managed-cluster 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-service/managed-cluster/0.15.0/avm/res/container-service/managed-cluster), [avm/res/kubernetes-configuration/extension 0.4.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/kubernetes-configuration/extension/0.4.0/avm/res/kubernetes-configuration/extension). The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them. The Kubernetes extension waits for the managed-cluster module using its name output. The stable release train, automatic minor upgrades, and container storage configuration remain enabled.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $50.98 | $1,550.52 | $18,606.24 |
| Including example usage | $51.43 | $1,564.32 | $18,771.84 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
