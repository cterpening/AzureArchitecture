# Azure Red Hat OpenShift (ARO)

Pattern #232 — Deploy a managed Red Hat OpenShift cluster on Azure with dedicated master/worker subnets, public API and ingress, and CAF-compliant tagging.

The [Bicep template](bicep/main.bicep) requires the secure parameter `spClientSecret`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_virtual_network` | Isolated VNet (10.0.0.0/8) |
| `azurerm_subnet` (master) | Master node subnet |
| `azurerm_subnet` (worker) | Worker node subnet |
| `azurerm_redhat_openshift_cluster` | ARO managed cluster |

## Usage

Choose a version offered by `az aro get-versions --location <region>` and set `TF_VAR_openshift_version`. For an existing cluster, keep its current version in this input while reviewing the plan. Changing the version in this AzureRM configuration replaces the cluster. Follow the service upgrade procedure for an in-place upgrade. [ARO support lifecycle](https://learn.microsoft.com/en-us/azure/openshift/support-lifecycle) and [ARO cluster upgrades](https://learn.microsoft.com/en-us/azure/openshift/howto-upgrade)

```bash
terraform init -backend=false
terraform validate
terraform plan
```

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
