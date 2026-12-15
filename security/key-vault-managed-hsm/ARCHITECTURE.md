# Architecture — Azure Key Vault + Managed HSM

## Design Decisions

- **RBAC authorization** instead of legacy access policies — finer-grained control, supports PIM
- **User-assigned identity** — portable across resources; identity lifecycle independent of app
- **Purge protection + 90-day soft-delete** — compliance requirement; prevents accidental key destruction
- **Standard_B1 HSM** — cost-effective single-tenant HSM; use for CMK and signing workloads only
- **DataClassification: Confidential** — encrypts all platform secrets

## Key Vault vs Managed HSM

| Feature | Key Vault Standard | Managed HSM |
|---|---|---|
| Key storage | Software | FIPS 140-2 Level 3 Hardware |
| Multi-tenancy | Shared | Single-tenant |
| [East US 2 USD retail](README.md#optional-managed-hsm) | $0.03 per 10,000 secret operations | $3.20 per Standard_B1 pool-hour, including soft-deleted time until purge |
| Use case | Secrets, certs, RSA keys | CMK, HSM-backed keys |

## RBAC Roles Used

| Role | Principal | Purpose |
|---|---|---|
| Key Vault Administrator | Deploying identity | Bootstrap secrets/keys |
| Key Vault Secrets User | App managed identity | Read-only secret access |

## Audit Architecture

```
Key Vault operations
       │
       ▼ AuditEvent logs
Log Analytics Workspace
       │
       ▼ KQL queries
Azure Monitor Alerts / Sentinel
```

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Confidential |
