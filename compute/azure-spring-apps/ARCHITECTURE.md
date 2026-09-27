# Architecture: Azure Spring Apps Enterprise

## Pattern Reference

- **Source**: [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)
- **Category**: Compute / Application Platform
- **Pattern ID**: #38

## Deprecation Notice

Azure Spring Apps is being retired on **31 March 2028**. New workloads should target **Azure Container Apps** (see pattern #28). This implementation documents the pattern for teams with existing Spring Apps investments.

## Components

| Resource | Purpose | SKU |
|----------|---------|-----|
| Azure Spring Apps Service | Managed Spring Cloud runtime | Standard |
| Spring Cloud App (`demo-app`) | Example Java microservice deployment | — |
| Application Insights | Distributed tracing, performance monitoring | Workspace-based |
| Log Analytics Workspace | Central log storage and query | PerGB2018 |

## Data Flow

```
Java Microservices (Spring Boot)
    └── Azure Spring Apps Service
         ├── Config Server (Git-backed configuration)
         ├── Service Registry (Eureka)
         └── Application Insights Agent → Log Analytics
```

## Managed Spring Cloud Components (Standard SKU)

- **Config Server**: Centralised externalized configuration backed by Git
- **Service Registry**: Eureka-based service discovery
- **Spring Cloud Gateway**: API gateway for microservices routing (Enterprise SKU)
- **Application Configuration Service**: Kubernetes-native config (Enterprise SKU)

## Security Design

- **Managed Identity**: System-assigned identity on each Spring App
- **Network Isolation**: VNet injection supported (not provisioned in this base pattern)
- **Secrets Management**: Integration with Azure Key Vault via Spring Cloud Azure SDK
- **TLS**: HTTPS enforced via custom domain binding

## Observability

- Application Insights Java agent auto-instrumented
- Connection string via `trace` block (Terraform) / resource reference (Bicep)
- Diagnostic logs: `ApplicationConsole`, `SystemLogs`
- Metrics: `AllMetrics` forwarded to Log Analytics

## CAF Tag Mapping

| Tag | Value |
|-----|-------|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |

## Migration Path

When migrating to Azure Container Apps:
1. Containerise Spring Boot apps (Buildpacks or Dockerfile)
2. Deploy to Azure Container Apps Environment
3. Replace Config Server with Azure App Configuration
4. Replace Service Registry with Container Apps built-in service discovery
5. See pattern #28 for the Container Apps Microservices reference architecture
