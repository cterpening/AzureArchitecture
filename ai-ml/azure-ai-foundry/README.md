# Azure AI Foundry

Pattern #236 — Deploy an Azure AI Foundry Hub and Project workspace with supporting Storage, Key Vault, and Application Insights for enterprise AI development.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_storage_account` | Artifact and dataset storage |
| `azurerm_key_vault` | Secrets and model key management |
| `azurerm_application_insights` | Monitoring and telemetry |
| ARM template deployment | AI Foundry Hub + Project (kind=Hub/Project) |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | ai-foundry |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- `kind = "Hub"` and `kind = "Project"` require API version 2024-01-01-preview — not available in azurerm 3.x
- ARM template deployment used for the Hub + Project workspaces
- The Hub is the organizational unit; Projects inherit connections from the Hub
- Projects can deploy models via the model catalog and build AI agents

## Terraform monitoring upgrade

Terraform exports account transaction metrics and enables read, write and delete logs on the storage service endpoints used by this starter. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)
