# Azure Container Apps Jobs

Pattern #229 — Azure Container Apps Jobs for scheduled or event-driven containerized batch workloads.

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
