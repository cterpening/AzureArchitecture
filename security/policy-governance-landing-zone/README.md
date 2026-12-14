# Azure Policy Governance Landing Zone

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

## Overview

Deploys a **Policy-driven Governance baseline** following CAF principles. Includes custom policy definitions (mandatory tags, allowed locations), a Policy Initiative (Set), and resource group/subscription-level assignments to enforce guardrails across the landing zone.

## Architecture

```
Subscription Scope (Bicep) / Resource Group Scope (Terraform)
├── Policy Definition: Require Mandatory CAF Tags (deny effect)
├── Policy Definition: Allowed Locations (deny effect)
├── Policy Initiative: CAF Baseline Governance
│   ├── → Require Mandatory CAF Tags
│   └── → Allowed Locations [eastus, eastus2, westeurope, northeurope]
├── Policy Assignment: CAF Baseline Governance
└── Log Analytics Workspace (policy compliance events)
```

## CAF Compliance

| Check | Status |
|-------|--------|
| Naming convention (log-) | ✅ |
| All 6 mandatory tags | ✅ |
| Policy initiative enforces CAF tags | ✅ |
| Location guardrails | ✅ |

> **Bicep Note**: Policy definitions and initiatives are subscription-scoped resources. The Bicep template uses `targetScope = 'subscription'` and deploys Log Analytics via a nested module.

## Usage

### Terraform

```hcl
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=govlz"
terraform -chdir=terraform apply -var="project_name=govlz"
```

### Bicep (subscription-scope deployment)

```bash
az deployment sub create \
  --location eastus \
  --template-file bicep/main.bicep \
  --parameters projectName=govlz
```

## Variables

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `project_name` | string | — | Project name (lowercase alphanumeric, max 12) |
| `environment` | string | `dev` | dev / staging / prod |
| `location` | string | `eastus` | Azure region |
| `allowed_locations` | list(string) | `["eastus","eastus2","westeurope","northeurope"]` | Approved deployment regions |
| `log_retention_days` | number | `30` | Log Analytics retention |

## References

- [Azure Policy documentation](https://learn.microsoft.com/en-us/azure/governance/policy/overview)
- [CAF Landing Zone governance](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/landing-zone/design-area/governance)
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-ptn-policyassignment 0.2.2](https://registry.terraform.io/modules/Azure/avm-ptn-policyassignment/azurerm/0.2.2). After initialization, run `python scripts/avm_terraform_plans.py security/policy-governance-landing-zone/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## AVM compatibility

**Bicep.** The original publishes two policy definitions and a policy set with three exported IDs. No Bicep resource module publishes either scoped definition type. The available pattern creates a policy assignment, which would enforce governance absent from the original. [Source 1](https://github.com/Azure/bicep-registry-modules/blob/avm/ptn/authorization/policy-assignment/0.5.4/avm/ptn/authorization/policy-assignment/main.bicep)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
