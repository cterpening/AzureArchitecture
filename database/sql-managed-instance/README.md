# Azure SQL Managed Instance

The [Raincode IMSql pilot](ims-rehost/) provisions an isolated database and compares IMS hierarchy, updates and return codes.

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

> **Source**: [Azure Architecture Center — SQL Managed Instance](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/sql-managed-instance-landing-zone)
> **Category**: Database
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

Deploys **Azure SQL Managed Instance** — a fully managed PaaS SQL Server with near-100% engine compatibility, dedicated VNet subnet, NSG, route table, managed identity, Key Vault, and audit diagnostic logging.

> **Note**: SQL MI provisioning takes 4–6 hours.

## Resources Deployed

For two-region SQL MI with hardware-protected customer-managed TDE, see the [Managed HSM rotation and recovery companion](hsm-tde/README.md). It provisions the regional identities, private endpoints, protected managed instances and failover group, and includes a repeatable restore exercise.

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
cd database/sql-managed-instance/terraform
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

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-sql-managedinstance 0.3.3](https://registry.terraform.io/modules/Azure/avm-res-sql-managedinstance/azurerm/0.3.3). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/sql-managed-instance/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/sql/managed-instance 0.5.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/sql/managed-instance/0.5.1/avm/res/sql/managed-instance). The instance uses the service-default connection policy, UTC, TLS 1.2 and geo-redundant backup storage where the original leaves them implicit. The module sends an Entra administrator type without adding an administrator identity.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $24.21 | $736.38 | $8,836.53 |
| Including example usage | $24.66 | $750.21 | $9,002.49 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
