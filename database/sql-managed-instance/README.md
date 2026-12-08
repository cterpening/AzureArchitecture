# Azure SQL Managed Instance

> **Source**: [Azure Architecture Center — SQL Managed Instance](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/sql-managed-instance-landing-zone)
> **Category**: Database
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

Deploys **Azure SQL Managed Instance** — a fully managed PaaS SQL Server with near-100% engine compatibility, dedicated VNet subnet, NSG, route table, managed identity, Key Vault, and audit diagnostic logging.

> **Note**: SQL MI provisioning takes 4–6 hours.

## Resources Deployed

- SQL Managed Instance (GP_Gen5, 4 vCores, 32 GB by default)
- Dedicated VNet + subnet with SQL MI delegation
- NSG + Route Table (required for SQL MI)
- Key Vault (RBAC), Log Analytics
- User-assigned managed identity

## CAF Compliance

- **Naming**: `sqlmi-`, `vnet-`, `kv-`, `log-`, `id-`
- **Tags**: 6 mandatory (DataClassification=Confidential)
- **Network**: Dedicated subnet, no public endpoint
- **Audit**: SQLSecurityAuditEvents → Log Analytics

## Deployment

```bash
cd database/sql-managed-instance
terraform init && terraform apply
# Allow 4-6 hours for provisioning
```

## References

- [SQL MI documentation](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/)
- [SQL MI networking](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/connectivity-architecture-overview)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform credentials

Inject `TF_VAR_sqlmi_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.
