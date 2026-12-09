# CI/CD Pipeline Architecture with Azure DevOps

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                        Azure DevOps Organization                     │
│                                                                       │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                     Azure DevOps Project                      │   │
│  │                                                               │   │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │   │
│  │  │ Azure Repos  │  │   Pipelines  │  │  Artifacts   │      │   │
│  │  │              │  │              │  │              │      │   │
│  │  │ • Source Code│  │ • Build      │  │ • NuGet Feed │      │   │
│  │  │ • IaC Files  │  │ • Test       │  │ • Packages   │      │   │
│  │  │ • Pipelines  │  │ • Deploy     │  │ • Artifacts  │      │   │
│  │  └──────┬───────┘  └──────┬───────┘  └──────────────┘      │   │
│  │         │                  │                                 │   │
│  └─────────┼──────────────────┼─────────────────────────────────┘   │
│            │                  │                                      │
└────────────┼──────────────────┼──────────────────────────────────────┘
             │                  │
             │                  │ Service Connection
             │                  ▼
             │         ┌─────────────────────────────────────┐
             │         │      Azure Subscription             │
             │         │                                     │
             │         │  ┌──────────────────────────────┐  │
             │         │  │    Resource Group (Dev)      │  │
             │         │  │                              │  │
             │         │  │  ┌────────────────────────┐ │  │
             │         │  │  │   App Service Plan     │ │  │
             │         │  │  │   ┌──────────────┐     │ │  │
             │         │  │  │   │  App Service │     │ │  │
             │         │  │  │   │  (Web App)   │     │ │  │
             │         │  │  │   └──────────────┘     │ │  │
             │         │  │  └────────────────────────┘ │  │
             │         │  │                              │  │
             │         │  │  ┌────────────────────────┐ │  │
             │         │  │  │   SQL Server           │ │  │
             │         │  │  │   ┌──────────────┐     │ │  │
             │         │  │  │   │ SQL Database │     │ │  │
             │         │  │  │   └──────────────┘     │ │  │
             │         │  │  └────────────────────────┘ │  │
             │         │  │                              │  │
             │         │  │  ┌────────────────────────┐ │  │
             │         │  │  │   Key Vault            │ │  │
             │         │  │  │   • Connection Strings │ │  │
             │         │  │  │   • API Keys           │ │  │
             │         │  │  └────────────────────────┘ │  │
             │         │  │                              │  │
             │         │  │  ┌────────────────────────┐ │  │
             │         │  │  │ Application Insights   │ │  │
             │         │  │  │ • Telemetry            │ │  │
             │         │  │  │ • Logs                 │ │  │
             │         │  │  └────────────────────────┘ │  │
             │         │  │                              │  │
             │         │  │  ┌────────────────────────┐ │  │
             │         │  │  │ Log Analytics          │ │  │
             │         │  │  │ Workspace              │ │  │
             │         │  │  └────────────────────────┘ │  │
             │         │  └──────────────────────────────┘  │
             │         │                                     │
             │         │  [Similar structure for Staging     │
             │         │   and Production environments]      │
             │         └─────────────────────────────────────┘
             │
             └──────────► Developer Workstation
                         • Git Client
                         • IDE (VS Code, Visual Studio)
                         • Azure CLI
                         • Terraform/Bicep
```

## Pipeline Flow

### 1. Continuous Integration (CI) Pipeline

```
Developer Push → Azure Repos
                     │
                     ▼
              ┌──────────────┐
              │ Trigger CI   │
              │ Pipeline     │
              └──────┬───────┘
                     │
                     ▼
              ┌──────────────┐
              │ Build Stage  │
              │              │
              │ • Restore    │
              │ • Build      │
              │ • Test       │
              │ • Publish    │
              └──────┬───────┘
                     │
                     ▼
              ┌──────────────┐
              │ Artifact     │
              │ Publishing   │
              │              │
              │ • App Package│
              │ • IaC Files  │
              └──────┬───────┘
                     │
                     ▼
              ┌──────────────┐
              │ Azure        │
              │ Artifacts    │
              └──────────────┘
```

### 2. Continuous Deployment (CD) Pipeline

```
CI Pipeline Complete
        │
        ▼
┌───────────────┐
│ Dev Deploy    │
│ (Automatic)   │
└───────┬───────┘
        │
        ▼
┌───────────────┐
│ Infrastructure│
│ Provisioning  │
│               │
│ • Terraform   │
│   or Bicep    │
└───────┬───────┘
        │
        ▼
┌───────────────┐
│ App Deploy    │
│               │
│ • Deploy to   │
│   App Service │
│ • Run Smoke   │
│   Tests       │
└───────┬───────┘
        │
        ▼
┌───────────────┐
│ Staging Deploy│
│ (Approval)    │
└───────┬───────┘
        │
        ▼
┌───────────────┐
│ Integration   │
│ Tests         │
└───────┬───────┘
        │
        ▼
┌───────────────┐
│ Production    │
│ Deploy        │
│ (Approval)    │
└───────┬───────┘
        │
        ▼
┌───────────────┐
│ Blue-Green    │
│ Deployment    │
│               │
│ • Deploy to   │
│   Slot        │
│ • Validate    │
│ • Swap Slots  │
└───────────────┘
```

## Component Details

### Azure DevOps Components

#### Azure Repos
- **Purpose**: Source control for application code and IaC templates
- **Branch Strategy**: GitFlow or GitHub Flow
- **Branch Policies**: 
  - Require pull request reviews
  - Require successful build
  - Require linked work items
  - Enforce merge strategy (squash or rebase)

#### Azure Pipelines
- **Build Pipeline**: Compiles code, runs tests, creates artifacts
- **Release Pipeline**: Deploys to environments with approval gates
- **Pipeline Types**: 
  - YAML pipelines (recommended, version-controlled)
  - Classic pipelines (UI-based, legacy)
- **Agents**: 
  - Microsoft-hosted agents (Ubuntu, Windows, macOS)
  - Self-hosted agents (custom environments)

#### Azure Artifacts
- **Package Feeds**: NuGet, npm, Maven, Python
- **Upstream Sources**: Proxy for public package sources
- **Retention Policies**: Automatic cleanup of old packages

### Azure Infrastructure Components

#### App Service
- **SKU Options**: 
  - B1 (Basic): Development/testing
  - S1 (Standard): Small production workloads
  - P1v2 (Premium): Production with scaling
- **Features**:
  - Deployment slots for blue-green deployments
  - Auto-scaling based on metrics
  - Custom domains and SSL certificates
  - VNet integration for private connectivity

#### SQL Database
- **Deployment Model**: Single database or elastic pool
- **SKU Options**:
  - Basic: Development/testing
  - Standard (S0-S12): Production workloads
  - Premium: High-performance requirements
- **Features**:
  - Automated backups
  - Point-in-time restore
  - Geo-replication for DR
  - Advanced threat protection

#### Key Vault
- **Secrets Management**: Connection strings, API keys, certificates
- **Access Policies**: RBAC or access policies
- **Integration**: 
  - App Service managed identity
  - Pipeline variable groups
  - Application configuration

#### Application Insights
- **Telemetry**: Request rates, response times, failure rates
- **Logging**: Application logs, traces, exceptions
- **Monitoring**: Availability tests, alerts, dashboards
- **Integration**: 
  - .NET SDK instrumentation
  - JavaScript snippet for client-side
  - Log Analytics for advanced queries

## Security Architecture

### Identity and Access Management

```
┌─────────────────────────────────────────────────────────┐
│                    Azure Active Directory                │
│                                                           │
│  ┌────────────────┐         ┌────────────────┐          │
│  │ Service        │         │ Managed        │          │
│  │ Principal      │         │ Identity       │          │
│  │ (Pipeline)     │         │ (App Service)  │          │
│  └────────┬───────┘         └────────┬───────┘          │
│           │                          │                   │
└───────────┼──────────────────────────┼───────────────────┘
            │                          │
            │ RBAC                     │ RBAC
            │ Contributor              │ Key Vault Secrets User
            ▼                          ▼
    ┌───────────────┐          ┌───────────────┐
    │ Resource      │          │ Key Vault     │
    │ Group         │          │               │
    └───────────────┘          └───────────────┘
```

### Network Security

```
┌─────────────────────────────────────────────────────────┐
│                    Virtual Network                       │
│                                                           │
│  ┌────────────────────────────────────────────────┐     │
│  │              App Service Subnet                 │     │
│  │                                                  │     │
│  │  ┌──────────────────────────────────────┐      │     │
│  │  │        App Service (VNet Integrated) │      │     │
│  │  └──────────────────────────────────────┘      │     │
│  └────────────────────────────────────────────────┘     │
│                                                           │
│  ┌────────────────────────────────────────────────┐     │
│  │           Private Endpoint Subnet               │     │
│  │                                                  │     │
│  │  ┌──────────────┐  ┌──────────────┐           │     │
│  │  │ SQL Database │  │  Key Vault   │           │     │
│  │  │ Private EP   │  │  Private EP  │           │     │
│  │  └──────────────┘  └──────────────┘           │     │
│  └────────────────────────────────────────────────┘     │
└─────────────────────────────────────────────────────────┘
```

## Deployment Strategies

### Blue-Green Deployment

```
Production Slot (Blue)          Staging Slot (Green)
┌──────────────────┐           ┌──────────────────┐
│ Current Version  │           │  New Version     │
│ v1.0.0           │           │  v1.1.0          │
│                  │           │                  │
│ 100% Traffic ────┼──────────►│  0% Traffic      │
└──────────────────┘           └──────────────────┘
                                        │
                                        │ Validate
                                        ▼
                                   ┌─────────┐
                                   │ Tests   │
                                   │ Pass    │
                                   └────┬────┘
                                        │
                                        │ Swap Slots
                                        ▼
Production Slot (Green)         Staging Slot (Blue)
┌──────────────────┐           ┌──────────────────┐
│  New Version     │           │ Current Version  │
│  v1.1.0          │           │ v1.0.0           │
│                  │           │                  │
│ 100% Traffic ────┼──────────►│  0% Traffic      │
└──────────────────┘           └──────────────────┘
                                   (Rollback Ready)
```

### Canary Deployment

```
Step 1: Deploy to 10% of users
┌──────────────────────────────────────┐
│ Production                            │
│                                       │
│ v1.0.0 (90%) ████████████████████░░  │
│ v1.1.0 (10%) ██░░░░░░░░░░░░░░░░░░░░  │
└──────────────────────────────────────┘

Step 2: Monitor metrics, increase to 50%
┌──────────────────────────────────────┐
│ Production                            │
│                                       │
│ v1.0.0 (50%) ██████████░░░░░░░░░░░░  │
│ v1.1.0 (50%) ██████████░░░░░░░░░░░░  │
└──────────────────────────────────────┘

Step 3: Full rollout to 100%
┌──────────────────────────────────────┐
│ Production                            │
│                                       │
│ v1.1.0 (100%) ████████████████████████│
└──────────────────────────────────────┘
```

## Infrastructure as Code

### Terraform Module Structure

```
devops/cicd-pipeline-azure-devops/terraform/
├── main.tf                 # Provider configuration
├── locals.tf              # Local values and transformations
├── variables.tf           # Input variables
├── outputs.tf             # Output values
├── terraform.tfvars.example
├── resource-group.tf      # Resource group
├── app-service.tf         # App Service and Plan
├── sql-database.tf        # SQL Server and Database
├── key-vault.tf           # Key Vault and secrets
├── monitoring.tf          # Application Insights, Log Analytics
├── storage.tf             # Storage account for artifacts
└── rbac.tf                # Role assignments
```

### Bicep Module Structure

```
devops/cicd-pipeline-azure-devops/bicep/
├── main.bicep             # Main orchestration
├── parameters.json        # Parameter values
├── modules/
│   ├── appService.bicep   # App Service module
│   ├── sqlDatabase.bicep  # SQL Database module
│   ├── keyVault.bicep     # Key Vault module
│   └── monitoring.bicep   # Monitoring module
└── README.md              # Bicep deployment guide
```

## Monitoring and Observability

### Application Insights Telemetry

```
Application → App Insights SDK → Application Insights
                                         │
                                         ├─► Metrics
                                         │   • Request rate
                                         │   • Response time
                                         │   • Failure rate
                                         │
                                         ├─► Logs
                                         │   • Traces
                                         │   • Exceptions
                                         │   • Custom events
                                         │
                                         └─► Availability
                                             • Ping tests
                                             • Multi-step tests
```

### Log Analytics Queries

```
Application Insights
        │
        ▼
Log Analytics Workspace
        │
        ├─► KQL Queries
        │   • Performance analysis
        │   • Error investigation
        │   • Usage patterns
        │
        ├─► Dashboards
        │   • Real-time metrics
        │   • Historical trends
        │
        └─► Alerts
            • Metric alerts
            • Log query alerts
            • Smart detection
```

## Design Decisions

### Why Azure DevOps?
- **Integrated Platform**: Complete DevOps toolchain in one place
- **YAML Pipelines**: Version-controlled, reusable pipeline definitions
- **Free Tier**: Generous free tier for small teams
- **Azure Integration**: Native integration with Azure services
- **Flexibility**: Supports multiple languages and platforms

### Why App Service?
- **PaaS Benefits**: Managed infrastructure, automatic patching
- **Deployment Slots**: Built-in blue-green deployment support
- **Scaling**: Easy horizontal and vertical scaling
- **Integration**: Native integration with Azure services
- **Cost-Effective**: Pay only for compute resources used

### Why Terraform and Bicep?
- **Terraform**: Multi-cloud support, large ecosystem, mature tooling
- **Bicep**: Azure-native, simpler syntax, better Azure integration
- **Both**: Provides choice for different team preferences and requirements

## Performance Considerations

### Build Performance
- Use caching for dependencies (NuGet, npm)
- Parallelize test execution
- Use incremental builds when possible
- Optimize Docker layer caching (if using containers)

### Deployment Performance
- Use deployment slots to minimize downtime
- Implement health checks before slot swap
- Use CDN for static assets
- Enable App Service local cache

### Application Performance
- Enable Application Insights profiling
- Use connection pooling for database
- Implement caching strategies (Redis, in-memory)
- Optimize database queries and indexes

## Disaster Recovery

### Backup Strategy
- **App Service**: Automated backups with 30-day retention
- **SQL Database**: Automated backups with point-in-time restore
- **Key Vault**: Soft-delete enabled with 90-day retention
- **Source Code**: Git repository with multiple remotes

### Recovery Procedures
1. **Application Rollback**: Swap deployment slots back
2. **Database Restore**: Point-in-time restore from automated backup
3. **Infrastructure Recovery**: Redeploy from IaC templates
4. **Secrets Recovery**: Restore from Key Vault soft-delete

## Compliance and Governance

### Azure Policy
- Enforce resource naming conventions
- Require specific tags on resources
- Restrict allowed resource types and locations
- Enforce encryption and security settings

### Audit Logging
- Enable Azure Activity Log
- Configure diagnostic settings for all resources
- Stream logs to Log Analytics
- Implement log retention policies

## API Management configuration delivery

The optional [API Management promotion workflow](examples/apiops/README.md) adds a source reader and target publishers to existing APIM services. The protected branch and Azure DevOps environment checks control promotion independently of the application deployment stages.

## Future Enhancements

- Multi-region deployment with Traffic Manager
- Container-based deployments with AKS
- Advanced deployment strategies (progressive exposure)
- Automated security scanning in pipeline
- Infrastructure drift detection
- Cost optimization automation
