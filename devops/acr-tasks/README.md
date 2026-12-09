# Azure Container Registry Tasks

Pattern #253 — Deploy ACR Standard with a build task that auto-builds a Docker image on a daily timer trigger.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_container_registry` | ACR Standard, admin disabled, MSI |
| `azurerm_container_registry_task` | Build task with daily timer trigger |

## Notes
- Replace `context_access_token` with a real GitHub PAT in production
- ACR Tasks support multi-step YAML tasks, base image updates, and event triggers

## Terraform credentials

Inject `TF_VAR_context_access_token` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-containerregistry-registry 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerregistry-registry/azurerm/0.9.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
