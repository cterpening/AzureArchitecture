# Azure Policy Initiatives

Pattern #223 — Custom Azure Policy Initiative (Policy Set) for CAF baseline governance.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_policy_definition` | Custom tag-requirement policy |
| `azurerm_policy_set_definition` | CAF Baseline Initiative |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)
