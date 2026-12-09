# Architecture — Azure Blueprints

## Pattern
Governance scaffolding for repeatable compliant environment deployments.

> ⚠️ **Deprecated**: Azure Blueprints retires January 31, 2027. New definitions and versions closed July 31, 2026. [Microsoft phased retirement schedule](https://learn.microsoft.com/en-us/azure/governance/blueprints/blueprint-retirement)

## Blueprint Concepts

```
Blueprint Definition (subscription scope)
  ├── Resource Group Artifact
  ├── ARM Template Artifact
  ├── Policy Assignment Artifact
  └── Role Assignment Artifact
          │
          ▼  Assign
Blueprint Assignment ──▶ Target Subscription
```

## Migration Strategy

1. Export blueprint artifacts as individual ARM/Bicep templates
2. Convert ARM to Bicep using `az bicep decompile`
3. Wrap in Terraform modules or Bicep modules
4. Replace blueprint assignments with CI/CD pipelines

## Key Design Decisions

1. **Blueprint artifacts** map directly to Bicep resources
2. **Policy assignments** → use `azurerm_resource_group_policy_assignment`
3. **Role assignments** → use `azurerm_role_assignment`
4. **Locks** → use `azurerm_management_lock`
