# Azure Tags Governance

Pattern #224 — Azure Policy to auto-inherit Resource Group tags onto child resources.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_policy_definition` | Tag inheritance modify policy |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
