# Azure Blueprints

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #171 — Governance scaffolding with Azure Blueprints (historical Blueprint guidance).

## Overview

Azure Blueprints enables repeatable deployment of compliant environments by bundling ARM templates, policies, and role assignments. Microsoft blocked new Blueprint definitions and versions on July 31, 2026. Final retirement is January 31, 2027. This starter deploys governance scaffolding without creating a Blueprint definition. Use template specs for versioned templates and deployment stacks for managed resource groups of assets. [Microsoft phased retirement schedule](https://learn.microsoft.com/en-us/azure/governance/blueprints/blueprint-retirement)

## Migration Path

| Old (Blueprints) | New (Recommended) |
|---|---|
| Blueprint definition | Bicep module / Terraform module |
| Blueprint artifacts | Bicep resource / Terraform resource |
| Blueprint assignment | `az deployment` / `terraform -chdir=terraform apply` |
| Resource group locks | Bicep `lock` / `azurerm_management_lock` |

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |

## References

- [Azure Blueprints overview](https://learn.microsoft.com/en-us/azure/governance/blueprints/overview)
- [Blueprints retirement](https://learn.microsoft.com/en-us/azure/governance/blueprints/overview#retire-azure-blueprints)
- [Migrate to Bicep](https://learn.microsoft.com/en-us/azure/governance/blueprints/migrate-from-blueprints)

## AVM compatibility

**Bicep.** The original Bicep declares zero deployable resources. Its two outputs document the service lifecycle and tags. A resource or pattern module would create new infrastructure.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Blueprint/blueprints. The native ARM deployment is an output-only placeholder and deploys no resource of the named workload type.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
