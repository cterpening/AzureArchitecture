# Azure Container Apps Jobs

**Category** compute. The base starter creates a manually triggered Container Apps job. An optional scheduled job mirrors MongoDB Atlas data into Fabric. Both infrastructure paths have local tests. [Terraform](azure-container-apps-jobs.tf) · [Bicep](bicep/main.bicep) · [Architecture](ARCHITECTURE.md)

The [Atlas-to-Fabric setup and recovery guide](examples/atlas-mirror/README.md) covers identity, Key Vault, initial copy, change-stream replay, deployment previews and verification.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_container_app_environment` | Container Apps environment |
| `azurerm_container_app_job` | Manual-trigger batch job |
| `azurerm_log_analytics_workspace` | Log destination |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-app-managedenvironment 0.2.1](https://registry.terraform.io/modules/Azure/avm-res-app-managedenvironment/azurerm/0.2.1). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
