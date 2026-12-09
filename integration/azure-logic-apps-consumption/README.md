# Azure Logic Apps Consumption

Pattern #214 — Azure Logic Apps Consumption plan workflow with system-assigned identity and Log Analytics.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_logic_app_workflow` | Consumption Logic App workflow |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-logic-workflow 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-logic-workflow/azurerm/0.2.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
