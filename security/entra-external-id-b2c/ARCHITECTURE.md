# Architecture — Microsoft Entra External ID (B2C)

## Design Decisions

- **App Service MSI** accesses Key Vault for B2C client secret — no secrets in app settings
- **B2C tenant is portal-provisioned** — cannot be created via ARM/Terraform today
- **Node.js 18 LTS** chosen as relying party runtime; replace with your stack
- **OIDC/OAuth2** — B2C issues JWT tokens consumed by the app via standard OIDC flow

## Authentication Flow

```
User Browser
     │
     ▼ GET /login
App Service (relying party)
     │ redirect_uri → B2C authorize endpoint
     ▼
Azure AD B2C Tenant
  ├─ User Flow: B2C_1_SignInSignUp
  │  ├─ email/password
  │  ├─ social providers (optional)
  │  └─ MFA (optional)
  └─ Returns id_token + access_token
     │
     ▼ callback with code
App Service
  ├─ Exchange code for tokens
  ├─ Validate JWT (B2C public keys)
  └─ Create session
```

## Token Claims

B2C tokens include standard OIDC claims plus custom claims defined in user flows:
- `sub` — unique user identifier
- `email` — verified email
- `name` — display name
- `tfp` — trust framework policy name (user flow)

## RBAC Summary

| Role | Principal | Scope |
|---|---|---|
| Key Vault Secrets User | App MSI | Key Vault |
| Key Vault Administrator | Deployer | Key Vault |

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Confidential |
