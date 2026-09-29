# Azure Spring Apps

Pattern #228 — Azure Spring Apps (Basic B0) for Java microservices hosting.

> ⚠️ Azure Spring Apps retires March 31, 2028. New workloads should use Azure Container Apps.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_spring_cloud_service` | Spring Apps service (Basic B0) |
| `azurerm_spring_cloud_app` | Spring application with system identity |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
