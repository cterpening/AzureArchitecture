# Azure Blueprints

Pattern #171 — Governance scaffolding with Azure Blueprints (deprecated, Nov 2026 retirement).

## Overview

Azure Blueprints enables repeatable deployment of compliant environments by bundling ARM templates, policies, and role assignments. **Note: Azure Blueprints is deprecated** and retires in November 2026. Microsoft recommends migrating to Bicep or Terraform for governance scaffolding.

## Migration Path

| Old (Blueprints) | New (Recommended) |
|---|---|
| Blueprint definition | Bicep module / Terraform module |
| Blueprint artifacts | Bicep resource / Terraform resource |
| Blueprint assignment | `az deployment` / `terraform apply` |
| Resource group locks | Bicep `lock` / `azurerm_management_lock` |

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |

## References

- [Azure Blueprints overview](https://learn.microsoft.com/en-us/azure/governance/blueprints/overview)
- [Blueprints retirement](https://learn.microsoft.com/en-us/azure/governance/blueprints/overview#retire-azure-blueprints)
- [Migrate to Bicep](https://learn.microsoft.com/en-us/azure/governance/blueprints/migrate-from-blueprints)
