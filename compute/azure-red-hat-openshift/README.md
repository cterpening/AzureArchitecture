# Azure Red Hat OpenShift (ARO)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

The [private financial-services profile](finance/README.md) adds firewall-routed private ARO, scoped identities and an isolated reconciliation workload with network and group-access tests.

## Terraform diagnostic export

The service documents OpenShift monitoring. The HCP cluster has a different ARM resource type. The Azure Monitor indexes do not confirm log or metric export for the exact ARM type `Microsoft.RedHatOpenShift/openShiftClusters`. The default keeps the workspace and skips the resource-level diagnostic setting. [Service monitoring documentation](https://learn.microsoft.com/azure/openshift/openshift-service-definitions) · [Azure resource log index](https://learn.microsoft.com/azure/azure-monitor/reference/logs-index) · [Azure metrics index](https://learn.microsoft.com/azure/azure-monitor/reference/metrics-index)

For an existing classic Azure Red Hat OpenShift resource, use `az monitor diagnostic-settings categories list --resource <resource-id> -o json`. Review metric export eligibility as well as the returned category names and groups. To enable an export, supply `resource_diagnostic_categories` with the confirmed `log_categories` or `log_groups`, and any confirmed `metrics`. Terraform reads the categories for that exact resource and checks the selection before submitting it. An unavailable API, missing permission, or rejected category requires investigation. [Category discovery](https://learn.microsoft.com/cli/azure/monitor/diagnostic-settings/categories#az-monitor-diagnostic-settings-categories-list)

**Existing Terraform state:** Before the first upgrade plan, inspect `azurerm_monitor_diagnostic_setting.main[0]` in state and the setting in Azure. Supply its current, supported categories to retain the same address. Leaving the new input null plans removal of a previously managed setting. Confirm continued collection before approving any removal. Setting `enable_monitoring=false` still disables all optional Terraform monitoring.

Pattern #232 — Deploy a managed Red Hat OpenShift cluster on Azure with dedicated master/worker subnets, public API and ingress, and CAF-compliant tagging.

The [Bicep template](bicep/main.bicep) requires the secure parameter `spClientSecret`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## IBM Maximo Application Suite

The [MAS readiness and installation guide](MAXIMO.md) covers IBM compatibility and licensing, initial worker sizing, application storage and database selection, and checks on an existing OpenShift cluster.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_virtual_network` | Isolated VNet (10.0.0.0/16) |
| `azurerm_subnet` (master) | Master node subnet |
| `azurerm_subnet` (worker) | Worker node subnet |
| `azurerm_redhat_openshift_cluster` | ARO managed cluster |

## Usage

Choose a version offered by `az aro get-versions --location <region>` and set `TF_VAR_openshift_version`. For an existing cluster, keep its current version in this input while reviewing the plan. Changing the version in this AzureRM configuration replaces the cluster. Follow the service upgrade procedure for an in-place upgrade. [ARO support lifecycle](https://learn.microsoft.com/en-us/azure/openshift/support-lifecycle) and [ARO cluster upgrades](https://learn.microsoft.com/en-us/azure/openshift/howto-upgrade)

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Existing network migration

Earlier revisions used a VNet of `10.0.0.0/8`, which includes the ARO pod CIDR. The corrected VNet is `10.0.0.0/16`. Both node subnets keep their existing addresses. Before applying to an existing VNet, inventory all deployed subnets, peerings, routes and additional address spaces and review the proposed change with its owner. A /16 shrink can exclude other allocations outside that prefix. Preserve any additional non-overlapping ranges needed by the estate and reconcile peerings before rollout. For the cluster's VNet, confirm the application service principal and the ARO resource-provider identity have the permissions in Microsoft's provisioning guide. [ARO network constraints](https://learn.microsoft.com/en-us/azure/openshift/concepts-networking) · [ARO identity and VNet setup](https://learn.microsoft.com/en-us/azure/openshift/quickstart-openshift-arm-bicep-template)

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | aro |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- Requires a Red Hat pull secret from [cloud.redhat.com](https://cloud.redhat.com) in production
- Service principal must be pre-created and granted `Contributor` on the VNet
- ARO provisions a separate managed resource group for cluster infrastructure
- Worker count is 3 by default (minimum for HA)

## Terraform credentials

Provide `TF_VAR_service_principal_client_id` for the OpenShift application and inject `TF_VAR_service_principal_client_secret` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-redhatopenshift-openshiftcluster 0.0.4](https://registry.terraform.io/modules/Azure/avm-res-redhatopenshift-openshiftcluster/azurerm/0.0.4). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings keep the metric categories selected at plan time through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.RedHatOpenShift/openShiftClusters.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $41.47 | $1,261.44 | $15,137.28 |
| Including example usage | $41.93 | $1,275.24 | $15,302.88 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
