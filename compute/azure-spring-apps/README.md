# Azure Spring Apps Enterprise

> ⚠️ **Deprecation Notice**: Azure Spring Apps is being retired on 31 March 2028. Microsoft recommends migrating workloads to **Azure Container Apps**. This pattern is implemented for reference and existing workload documentation purposes.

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
