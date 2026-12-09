# Azure Static Web Apps + API

Pattern #211 — Azure Static Web Apps (Standard SKU) with Application Insights for full-stack JAMstack apps.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_static_web_app` | Static Web App (Standard) |
| `azurerm_application_insights` | Application Insights |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-web-staticsite 0.7.0](https://registry.terraform.io/modules/Azure/avm-res-web-staticsite/azurerm/0.7.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
