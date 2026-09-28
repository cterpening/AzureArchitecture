# Architecture Decision Record — AKS Workload Identity

## Status
Accepted

## Context
Kubernetes workloads traditionally require mounting secrets or using pod managed identity (deprecated) to access Azure resources. Workload Identity is the recommended replacement, using the OIDC federation standard to exchange Kubernetes service account tokens for Azure AD access tokens.

## Decision
Enable OIDC issuer and Workload Identity on the AKS cluster. Create a user-assigned managed identity with a federated credential that trusts the specific namespace/service-account combination. Grant that identity `Key Vault Secrets User` for secret access.

## Key Design Decisions

### 1. OIDC Issuer + Workload Identity
Both `oidc_issuer_enabled` and `workload_identity_enabled` must be set on the cluster. The OIDC issuer exposes the cluster's public OIDC discovery document, which Azure AD uses to validate Kubernetes-issued JWTs.

### 2. Federated Identity Credential Subject
The subject format `system:serviceaccount:<namespace>:<sa-name>` strictly scopes the trust to a single service account. This prevents any other pod/namespace from impersonating the identity.

### 3. RBAC on Key Vault (not Access Policies)
`enableRbacAuthorization: true` on Key Vault is required. Access policies do not work with managed identity + RBAC. Assign `Key Vault Secrets User` to allow secret reads; do not assign `Key Vault Administrator` to production workloads.

### 4. SystemAssigned Identity on AKS
The cluster itself uses a system-assigned identity for its own Azure operations (e.g., node pool VMSS management). The workload identity is a separate user-assigned identity for application workloads.

## Consequences
- **Positive**: No long-lived credentials — tokens are short-lived (~1h) and automatically rotated
- **Positive**: Strict namespace/service-account scoping limits blast radius
- **Negative**: Requires annotation on both the Kubernetes service account and each pod spec
- **Trade-off**: OIDC federation requires outbound connectivity from the cluster to Azure AD token endpoint

## References
- [AKS Workload Identity](https://learn.microsoft.com/azure/aks/workload-identity-overview)
- [Federated identity credentials](https://learn.microsoft.com/azure/active-directory/develop/workload-identities-overview)
- [Key Vault RBAC authorization](https://learn.microsoft.com/azure/key-vault/general/rbac-guide)
