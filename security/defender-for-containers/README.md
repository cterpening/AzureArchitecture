# Azure Defender for Containers

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #252 — Enable Microsoft Defender for Containers at subscription scope with an AKS cluster configured with the Defender (OMS agent) add-on.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_log_analytics_workspace` | Defender telemetry |
| `azurerm_security_center_subscription_pricing` | Enables Defender for Containers tier |
| `azurerm_kubernetes_cluster` | AKS with `microsoft_defender` add-on |

## Notes
- Defender for Containers provides runtime threat detection, vulnerability assessment, and compliance
- `microsoft_defender` block on AKS deploys the Defender DaemonSet (Defender agent)
- Subscription pricing must be enabled (`Standard` tier) for full protection

Set `enable_monitoring = false` to skip additional AKS diagnostic settings. Defender keeps its workspace and sensor integration in both modes. Terraform retains the existing workspace through an explicit state-address move.

The native Terraform root defaults `oidc_issuer_enabled` to `false` to preserve its earlier configuration. When adopting a cluster with an enabled OIDC issuer, set `oidc_issuer_enabled = true` before planning. Disabling an enabled issuer forces cluster replacement. [AKS OIDC issuer behavior](https://learn.microsoft.com/azure/aks/use-oidc-issuer)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-containerservice-managedcluster 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerservice-managedcluster/azurerm/0.9.0). After initialization, run `python scripts/avm_terraform_plans.py security/defender-for-containers/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py security/defender-for-containers/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-service/managed-cluster 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-service/managed-cluster/0.15.0/avm/res/container-service/managed-cluster). The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.61 | $140.16 | $1,681.92 |
| Including example usage | $5.06 | $153.96 | $1,847.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
