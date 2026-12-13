# Microsoft Entra External ID (B2C)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #235 — Deploy an Azure AD B2C (Entra External ID) tenant with PremiumP1 SKU for customer identity and access management (CIAM).

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_aadb2c_directory` | Azure AD B2C tenant (PremiumP1) |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | entra-b2c |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Confidential |

## Notes

- Domain name must be globally unique (`.onmicrosoft.com`)
- `data_residency_location = "United States"` — choose based on compliance requirements
- PremiumP1 enables conditional access, MFA, and custom domains
- B2C tenant is separate from the Azure subscription directory
- User flows and custom policies are configured post-deployment in the B2C portal

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.AzureActiveDirectory/b2cDirectories.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.AzureActiveDirectory/b2cDirectories.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.38 | $11.50 | $138.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
