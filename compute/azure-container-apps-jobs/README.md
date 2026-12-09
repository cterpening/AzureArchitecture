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
