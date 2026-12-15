# CI/CD Pipeline with Azure DevOps

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

The [reviewed infrastructure pipeline](examples/reviewed-infrastructure/README.md) applies signed Terraform plans or reviewed Bicep changes through staging and production.

The [Microsoft 365 tenant policy pipeline](examples/m365-teams/) compiles a Microsoft365DSC Teams policy, compares staging and production state, and supports an approved rollback through Azure DevOps.

The [AKS release pipeline](examples/aks-release/README.md) promotes an immutable image through staging and production. Choose its Helm delivery mode to publish a versioned OCI chart, verify the live service response and roll back failed upgrades.

This implementation provides a foundational CI/CD pipeline architecture using Azure DevOps for .NET applications. It demonstrates best practices for continuous integration and continuous deployment, including automated builds, testing, infrastructure provisioning, and application deployment to Azure App Service.

## Source
- Browse Index: https://learn.microsoft.com/en-us/azure/architecture/browse/
- Original Source Article: https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/devops-dotnet-baseline
- Source Status: Implemented

## Classification
- Category: devops
- Implementation Status: in-progress
- Solution Slug: `cicd-pipeline-azure-devops`

## Architecture Overview
This solution implements a complete CI/CD pipeline using Azure DevOps services including Azure Repos for source control, Azure Pipelines for build and deployment automation, and Azure Artifacts for package management. The infrastructure includes Azure App Service for hosting the application, Azure SQL Database for data persistence, Application Insights for monitoring, and Key Vault for secrets management.

## Key Features
- **Automated CI/CD**: Complete build, test, and deployment automation
- **Infrastructure as Code**: Terraform and Bicep templates for reproducible infrastructure
- **Multi-stage Pipelines**: Separate build, test, and deployment stages
- **Environment Management**: Support for dev, staging, and production environments
- **Security Integration**: Key Vault integration for secrets and connection strings
- **Monitoring**: Application Insights for performance and availability monitoring
- **Artifact Management**: Azure Artifacts for NuGet packages and build artifacts

## Deployed Azure Resources
- **Azure DevOps Organization**: Container for projects and pipelines
- **Azure DevOps Project**: Source control, pipelines, and artifacts
- **Azure App Service Plan**: Hosting infrastructure for web applications
- **Azure App Service**: Web application hosting
- **Azure SQL Database**: Relational database for application data
- **Azure SQL Server**: Database server instance
- **Application Insights**: Application performance monitoring
- **Log Analytics Workspace**: Centralized logging and analytics
- **Azure Key Vault**: Secrets and certificate management
- **Storage Account**: Pipeline artifacts and logs storage

## Prerequisites
- Azure subscription with appropriate permissions
- Azure DevOps organization (free tier available)
- Terraform >= 1.0 or Azure CLI with Bicep
- Azure CLI installed and configured
- Git for source control
- .NET SDK (for application development)

## Architecture Components

### Azure DevOps Services
- **Azure Repos**: Git repositories for source code and IaC templates
- **Azure Pipelines**: YAML-based CI/CD pipelines
- **Azure Artifacts**: Package feeds for NuGet and npm packages
- **Azure Boards**: Work item tracking (optional)

### Azure Infrastructure
- **App Service**: PaaS hosting for .NET web applications
- **SQL Database**: Managed relational database
- **Key Vault**: Centralized secrets management
- **Application Insights**: APM and monitoring
- **Storage Account**: Build artifacts and logs

### Pipeline Stages
1. **Build Stage**: Compile code, run unit tests, create artifacts
2. **Infrastructure Stage**: Provision or update Azure resources
3. **Deploy Stage**: Deploy application to App Service
4. **Test Stage**: Run integration and smoke tests
5. **Approval Gates**: Manual approval for production deployments

## Configuration Options

### Terraform Variables
- `project_name`: Base name for all resources
- `environment`: Environment name (dev, staging, prod)
- `location`: Azure region for resource deployment
- `app_service_sku`: App Service plan SKU (B1, S1, P1v2, etc.)
- `sql_database_sku`: SQL Database SKU
- `enable_monitoring`: Enable Application Insights
- `enable_key_vault`: Enable Key Vault for secrets

### Pipeline Variables
- `azureSubscription`: Azure service connection name
- Set `devResourceGroupName`, `stagingResourceGroupName`, `prodResourceGroupName` and the corresponding `devWebAppName`, `stagingWebAppName` and `prodWebAppName` in the example's variable group.
- Set the CI pipeline's `infrastructureSource` to the application's infrastructure directory (default `infra`). Set `infrastructureTemplate` to the Bicep entry file relative to that directory. Set `devInfrastructureParameters`, `stagingInfrastructureParameters` and `prodInfrastructureParameters` to the respective JSON parameter files. Store secrets in Key Vault and use parameter references.
- The sample uses Azure DevOps Services pipeline artifacts. Replace the CI pipeline name in the [CD pipeline](examples/azure-pipelines-cd.yml), keep its [step templates](examples/templates) beside it, and configure target resource groups and environment approvals before use.

## Security Considerations

### Identity and Access
- Use Azure DevOps service connections with managed identities
- Implement least-privilege access for service principals
- Enable Azure AD authentication for Azure DevOps
- Use variable groups for environment-specific secrets

### Secrets Management
- Store all secrets in Azure Key Vault
- Reference Key Vault secrets in pipelines using variable groups
- Never commit secrets to source control
- Rotate secrets regularly using automated processes

### Network Security
- Enable App Service VNet integration for private connectivity
- Use private endpoints for SQL Database and Key Vault
- Implement network security groups and firewall rules
- Enable Azure DDoS Protection for production environments

### Code Security
- Implement branch policies and pull request reviews
- Run static code analysis and security scanning
- Use dependency scanning for vulnerable packages
- Enable Azure DevOps security features (secret scanning, etc.)

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.57 | $17.31 | $207.69 |
| Including example usage | $0.96 | $29.10 | $349.14 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


### Azure DevOps Costs
- **Free Tier**: 1 free parallel job, unlimited private repos
- **Additional Parallel Jobs**: $40/month per Microsoft-hosted job
- **Self-hosted Agents**: Free, but requires VM infrastructure

### Azure Infrastructure Costs (Monthly Estimates)
- **App Service (B1)**: ~$13/month
- **App Service (S1)**: ~$70/month
- **SQL Database (Basic)**: ~$5/month
- **SQL Database (S0)**: ~$15/month
- **Application Insights**: Pay-as-you-go, ~$2-10/month for small apps
- **Key Vault**: $0.03 per 10,000 operations
- **Storage Account**: ~$1-5/month

### Cost Optimization
- Use Azure DevOps free tier for small teams
- Implement self-hosted agents for cost savings
- Use App Service deployment slots instead of separate environments
- Enable auto-scaling only when needed
- Use Azure Reservations for predictable workloads

## Operational Considerations

### Deployment Strategy
- **Blue-Green Deployment**: Use App Service deployment slots
- **Canary Releases**: Gradual rollout with traffic splitting
- **Rollback Capability**: Quick rollback using slot swaps
- **Database Migrations**: Use EF Core migrations or SQL scripts

### Monitoring and Alerting
- Configure Application Insights for application monitoring
- Set up availability tests for endpoint monitoring
- Create alert rules for critical metrics
- Implement log analytics queries for troubleshooting
- Use Azure Monitor dashboards for visualization

### Backup and Recovery
- Enable automated backups for App Service
- Configure SQL Database automated backups
- Implement point-in-time restore procedures
- Document disaster recovery procedures
- Test recovery processes regularly

### Pipeline Maintenance
- Keep pipeline templates up to date
- Review and update dependencies regularly
- Monitor pipeline execution times
- Optimize build and deployment processes
- Document pipeline customizations

## Known Gaps
- Azure DevOps organization must be created manually
- Service connections require manual configuration
- Branch policies and security settings not automated
- Multi-region deployment requires additional configuration
- Container-based deployments not included in this baseline

## Next Steps
1. Create Azure DevOps organization and project
2. Configure service connections to Azure subscription
3. Import pipeline YAML files to Azure Repos
4. Set up variable groups for environment-specific values
5. Configure branch policies and pull request requirements
6. Run initial pipeline to provision infrastructure
7. Deploy sample application to validate setup
8. Configure monitoring and alerting
9. Document team-specific processes and procedures
10. Implement additional security controls as needed

## Related Patterns
- [Basic Web Application on Azure](../../web/basic-web-application/)
- [Multi-Region Web Application](../../web/multi-region-web-app/)
- [AKS Baseline Architecture](../../compute/aks-baseline/) (for container deployments)

## Additional Resources
- [Azure DevOps Documentation](https://learn.microsoft.com/en-us/azure/devops/)
- [Azure Pipelines YAML Schema](https://learn.microsoft.com/en-us/azure/devops/pipelines/yaml-schema/)
- [App Service Deployment Best Practices](https://learn.microsoft.com/en-us/azure/app-service/deploy-best-practices)
- [Infrastructure as Code Best Practices](https://learn.microsoft.com/en-us/azure/architecture/framework/devops/iac)

## Runtime upgrade

The [APIOps CLI example](examples/apiops/README.md) extracts an existing API, tests the reviewed change, and promotes the approved commit through test and production. Both infrastructure entry points support optional service-scoped pipeline grants. The example documents separate identities, approvals and resource costs.

Set `ARM_SUBSCRIPTION_ID` or configure an explicit subscription ID for AzureRM 4. Review the plan and test deployed code and dependencies on the .NET 10 stack in both production and staging slots before switching traffic.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 8 mock plans run locally. The workload uses [avm-res-web-site 0.25.1](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1). The workload runs on App Service with the original operating system, runtime and per-site settings. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/cicd-pipeline-azure-devops/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
