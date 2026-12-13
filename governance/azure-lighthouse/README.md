# Azure Lighthouse (CSP Delegation)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Summary
Azure Lighthouse enables cross-tenant delegated access for Managed Service Providers (MSPs) and Cloud Solution Providers (CSPs). This pattern creates a Lighthouse definition granting scoped Reader and Contributor access, then assigns it to the customer subscription.

## Source
[Azure Lighthouse overview](https://learn.microsoft.com/en-us/azure/lighthouse/overview)

## Category
governance

## Status
✅ implemented

## Architecture Overview
A Lighthouse definition specifies the managing tenant ID and authorisation entries (principal + role). The definition is then assigned to the customer subscription, creating the cross-tenant delegation. MSP engineers see the customer subscription in their Azure portal under delegated access.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_lighthouse_definition` | Delegation definition with RBAC authorisations |
| `azurerm_lighthouse_assignment` | Assignment activating the delegation |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- `Owner` role on the customer subscription
- Managing tenant ID and principal (group/user) object IDs from the MSP

## Usage
```bash
cd governance/azure-lighthouse/terraform
cp terraform.tfvars.example terraform.tfvars
# Set managing_tenant_id and managing_principal_id to real values
terraform init && terraform validate && terraform plan
```

## Customisation
- Replace Reader/Contributor roles with least-privilege custom roles
- Scope the definition to a resource group instead of subscription
- Add `eligible_authorization` blocks for JIT (just-in-time) elevated access

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## AVM compatibility

**Bicep.** All three published Lighthouse releases use one registrationId for both subscription resources. The original derives separate registration and assignment GUIDs and exposes both IDs. The module cannot preserve both identities. [Source 1](https://github.com/Azure/bicep-registry-modules/blob/avm/res/managed-services/registration-definition/0.1.2/avm/res/managed-services/registration-definition/main.bicep)

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.ManagedServices/registrationDefinitions.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
