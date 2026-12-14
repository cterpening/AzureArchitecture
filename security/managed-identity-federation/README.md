# Azure Managed Identity Federation (Workload Identity)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
User-assigned managed identity with a federated identity credential linking an AKS service account to Azure AD. Enables passwordless authentication from Kubernetes workloads to Azure services via OIDC token exchange.

## Source
[Workload identity federation overview](https://learn.microsoft.com/en-us/azure/active-directory/workload-identities/workload-identity-federation)

## Category
security

## Status
✅ implemented

## Architecture Overview
A user-assigned managed identity is created. A federated identity credential is configured with the AKS cluster OIDC issuer URL and the Kubernetes service account subject (`system:serviceaccount:namespace:name`). The identity is granted `Storage Blob Data Reader` as an example RBAC assignment.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_user_assigned_identity` | User-assigned managed identity |
| `azurerm_federated_identity_credential` | OIDC federation to AKS service account |
| `azurerm_role_assignment` | Storage Blob Data Reader (example) |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- AKS cluster with OIDC issuer enabled
- Set `aks_oidc_issuer_url` to the cluster OIDC URL

## Usage

Native Terraform uses AzureRM 5.16.0. Set `ARM_SUBSCRIPTION_ID` to the intended subscription and copy the cluster's OIDC issuer URL, including any trailing slash, into `aks_oidc_issuer_url`. Replace the example service account name and namespace with those used by the workload.

```bash
cd security/managed-identity-federation/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

For a local check, run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5 from the same directory. The two mock plans cover the default and custom service accounts, issuer matching, the subscription-scoped reader grant, and the monitoring switch.

## Customisation
- Change RBAC role to least privilege for the specific Azure service
- Add multiple federated credentials for different service accounts
- Use with Azure Container Apps for non-AKS workloads

## Terraform monitoring upgrade

For an existing installation, follow the AzureRM major-version upgrade steps and save a state-backed plan with the default refresh enabled so AzureRM reads the deployed credential’s parent. Check the federated credential's parent managed identity ARM ID, issuer, subject and audience. A different parent forces replacement. The role assignment should still grant that identity `Storage Blob Data Reader` at the subscription scope. [Credential state upgrade](../../catalog/terraform-provider-review.md#december-11-federated-credential-migrations) · [AzureRM federated credential](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/r/federated_identity_credential.html.markdown)

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-managedidentity-userassignedidentity 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-managedidentity-userassignedidentity/azurerm/0.6.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py security/managed-identity-federation/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/managed-identity/user-assigned-identity 0.6.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/managed-identity/user-assigned-identity/0.6.0/avm/res/managed-identity/user-assigned-identity).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
