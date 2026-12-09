# Azure Policy Initiatives

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #223 — Custom Azure Policy Initiative (Policy Set) for CAF baseline governance.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_policy_definition` | Custom tag-requirement policy |
| `azurerm_policy_set_definition` | CAF Baseline Initiative |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## AVM compatibility

**Bicep.** This subscription deployment creates one policy definition and one policy-set definition. No matching definition or initiative Bicep AVM is published. Policy assignment would deploy a different resource, and ALZ patterns publish management-group scope policy.

**Terraform.** The starter defines subscription policy artifacts without assigning them. The published assignment pattern requires a policy definition ID and creates a new assignment. The ALZ pattern creates its custom policy artifacts at management-group scope.
