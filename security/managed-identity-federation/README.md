# Azure Managed Identity Federation (Workload Identity)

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
```bash
cd security/managed-identity-federation
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Change RBAC role to least privilege for the specific Azure service
- Add multiple federated credentials for different service accounts
- Use with Azure Container Apps for non-AKS workloads

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)
