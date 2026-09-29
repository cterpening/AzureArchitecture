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
