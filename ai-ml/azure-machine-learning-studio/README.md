# Azure Machine Learning Studio

Pattern #219 — Azure Machine Learning Workspace with supporting infrastructure for model training and deployment.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_machine_learning_workspace` | AML Workspace |
| `azurerm_storage_account` | Default datastore |
| `azurerm_key_vault` | Secrets store |
| `azurerm_application_insights` | Experiment tracking |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-machinelearningservices-workspace 0.10.0](https://registry.terraform.io/modules/Azure/avm-res-machinelearningservices-workspace/azurerm/0.10.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
