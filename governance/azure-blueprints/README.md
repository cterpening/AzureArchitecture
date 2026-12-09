# Azure Blueprints

Pattern #171 — Governance scaffolding with Azure Blueprints (historical Blueprint guidance).

## Overview

Azure Blueprints enables repeatable deployment of compliant environments by bundling ARM templates, policies, and role assignments. Microsoft blocked new Blueprint definitions and versions on July 31, 2026. Final retirement is January 31, 2027. This starter deploys governance scaffolding without creating a Blueprint definition. Use template specs for versioned templates and deployment stacks for managed resource groups of assets. [Microsoft phased retirement schedule](https://learn.microsoft.com/en-us/azure/governance/blueprints/blueprint-retirement)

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
