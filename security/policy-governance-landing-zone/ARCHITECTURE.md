# Architecture: Azure Policy Governance Landing Zone

## Pattern Reference

- **Source**: [Azure Policy overview](https://learn.microsoft.com/en-us/azure/governance/policy/overview)
- **Category**: Security / Governance
- **Pattern ID**: #45

## Components

| Resource | Purpose |
|----------|---------|
| Policy Definition: Require Tags | Deny resources without all 6 mandatory CAF tags |
| Policy Definition: Allowed Locations | Deny deployment outside approved regions |
| Policy Initiative | Groups both policies into a single assignable unit |
| Policy Assignment | Applies initiative to resource group scope |
| Log Analytics Workspace | Compliance log collection |

## Policy Hierarchy

```
Management Group (optional — not provisioned here)
  └── Subscription
       ├── Policy Definitions (custom, subscription scope)
       ├── Policy Initiative (CAF Baseline)
       └── Resource Group
            └── Policy Assignment (initiative applied)
```

## Policies Included

| Policy | Effect | Trigger |
|--------|--------|---------|
| Require Mandatory CAF Tags | **Deny** | Missing any of: Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification |
| Allowed Locations | **Deny** | `location` not in approved list |

## CAF Mandatory Tags

The following tags are enforced on all `Indexed` resources (non-global, non-extension types):

| Tag | Meaning |
|-----|---------|
| `Environment` | Lifecycle stage (dev/staging/prod) |
| `Workload` | Application or service name |
| `ManagedBy` | Deployment tooling (Terraform/Bicep/Manual) |
| `Owner` | Team responsible |
| `CostCenter` | Billing allocation |
| `DataClassification` | Data sensitivity level |

## Bicep Scope Note

Policy definitions and set definitions must be deployed at subscription scope or above. The Bicep template uses `targetScope = 'subscription'` and creates the resource group within the same deployment. Deploy with:
```bash
az deployment sub create --location eastus --template-file bicep/main.bicep --parameters projectName=govlz
```

## Extending Governance

To add management-group scope coverage:
1. Promote definitions to management group scope
2. Use `az deployment mg create` for Bicep / `azurerm_management_group_policy_assignment` for Terraform
3. Add policy for HTTPS enforcement, approved VM images, encryption requirements

## CAF Tag Mapping

| Tag | Value |
|-----|-------|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
