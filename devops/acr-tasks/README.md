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
