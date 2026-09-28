# Azure Spring Apps Enterprise

> ⚠️ **RETIREMENT NOTICE — 31 March 2028**: Azure Spring Apps is being retired. **Do not start new projects on Azure Spring Apps.** Microsoft strongly recommends migrating existing workloads to [Azure Container Apps](https://learn.microsoft.com/en-us/azure/spring-apps/migration/migrate-to-azure-container-apps-overview). This pattern is kept for reference and to support in-flight migration planning.

## Migration Path

Microsoft recommends migrating all Azure Spring Apps workloads to **Azure Container Apps** before 31 March 2028.

### Migration Steps

1. **Assess your apps** — inventory Spring Cloud components in use (Config Server, Service Registry, Circuit Breaker)
2. **Provision Azure Container Apps** — use the `compute/container-apps-microservices/` pattern in this repo as the target
3. **Migrate Config Server** → Azure App Configuration + Spring Cloud Azure Config
4. **Migrate Service Registry** → Azure Container Apps built-in service discovery (Dapr or DNS)
5. **Update CI/CD** — replace Spring Apps deployment tasks with `az containerapp update`
6. **Redirect traffic** — use Azure Front Door or Traffic Manager for blue/green cutover
7. **Decommission** Spring Apps service after validation

### Resources

- [Official Migration Guide](https://learn.microsoft.com/en-us/azure/spring-apps/migration/migrate-to-azure-container-apps-overview)
- [Azure Container Apps documentation](https://learn.microsoft.com/en-us/azure/container-apps/)
- [Target pattern: Container Apps Microservices](../../compute/container-apps-microservices/)

## Overview

Deploys an Azure Spring Apps service with Application Insights integration for observability, supporting Java microservices with managed Spring Cloud components (Config Server, Service Discovery, Circuit Breaker).

## Architecture

```
Resource Group
├── Azure Spring Apps Service (Standard/Enterprise SKU)
│   └── demo-app (Spring Cloud App, System-assigned identity)
├── Application Insights (Java, workspace-based)
└── Log Analytics Workspace
```

## CAF Compliance

| Check | Status |
|-------|--------|
| Naming convention (spring-, appi-, log-) | ✅ |
| All 6 mandatory tags | ✅ |
| System-assigned managed identity | ✅ |
| Diagnostic settings → Log Analytics | ✅ |
| App Insights tracing | ✅ |

## Usage

### Terraform

```hcl
terraform init
terraform plan -var="project_name=myapp"
terraform apply -var="project_name=myapp"
```

### Bicep

```bash
az group create --name rg-myapp-dev --location eastus
az deployment group create \
  --resource-group rg-myapp-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp
```

## Variables

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `project_name` | string | — | Project name (lowercase alphanumeric, max 12) |
| `environment` | string | `dev` | dev / staging / prod |
| `location` | string | `eastus` | Azure region |
| `spring_sku` | string | `Standard` | Basic / Standard / Enterprise |
| `log_retention_days` | number | `30` | Log Analytics retention |
| `owner` | string | `App-Team` | Owner tag |
| `cost_center` | string | `Engineering` | Cost center tag |

## References

- [Azure Spring Apps Documentation](https://learn.microsoft.com/en-us/azure/spring-apps/)
- [Migrate to Azure Container Apps](https://learn.microsoft.com/en-us/azure/spring-apps/migration/migrate-to-azure-container-apps-overview)
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)
