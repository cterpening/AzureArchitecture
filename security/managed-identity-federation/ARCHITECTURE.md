# Architecture — Azure Managed Identity Federation (Workload Identity)

## Pattern #159

## Overview
Workload Identity Federation enables Kubernetes pods (or GitHub Actions, etc.) to exchange their native OIDC token for an Azure AD access token via a user-assigned managed identity, eliminating the need for stored secrets.

## Component Diagram
```
  Kubernetes Pod (AKS)
        │
        │ OIDC token (service account JWT)
        ▼
  [ Azure AD Token Exchange ]
  (OIDC issuer = AKS OIDC URL)
        │
        ▼
  [ User-Assigned Managed Identity ]
  (federated credential)
        │
        ▼
  [ Azure Service (e.g. Storage, Key Vault, Cosmos) ]
  (via RBAC role assignment)
```

## Key Design Decisions
- **No secrets stored** — OIDC tokens are short-lived and hardware-attested
- **User-assigned identity** can be shared across multiple pods/services
- **Subject constraint** ensures only the named service account can exchange tokens

## Security Controls
- Token exchange is scoped to specific AKS cluster OIDC issuer
- RBAC role assignment uses least-privilege principle
- No credentials in Kubernetes secrets or environment variables

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
