# Azure Container Registry Tasks

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #253 — Deploy ACR Standard with a build task that auto-builds a Docker image on a daily timer trigger.

The timer runs at 02:00 UTC and builds `myapp:{{.Run.ID}}` from the Azure Samples Dockerfile. [Sample build file](https://github.com/Azure-Samples/acr-tasks/blob/main/hello-world.dockerfile)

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

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-containerregistry-registry 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerregistry-registry/azurerm/0.9.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/acr-tasks/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-registry/registry/task 0.1.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-registry/registry/task/0.1.1/avm/res/container-registry/registry/task). The published task builds Azure Samples hello-world.dockerfile on the original daily 02:00 UTC schedule. The custom scenario changes the registry name and target region.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.67 | $20.28 | $243.31 |
| Including example usage | $1.12 | $34.08 | $408.91 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
