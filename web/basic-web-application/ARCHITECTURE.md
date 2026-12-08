# Basic Web Application - Architecture Documentation

## Overview

This architecture implements a foundational pattern for hosting web applications on Azure using managed services. It demonstrates best practices for deploying a scalable, secure, and monitored web application with a relational database backend.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                         Azure Cloud                              │
│                                                                   │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │                    Resource Group                           │ │
│  │                                                              │ │
│  │  ┌──────────────┐         ┌─────────────────┐             │ │
│  │  │              │         │                 │             │ │
│  │  │  App Service │────────▶│  Azure SQL      │             │ │
│  │  │  (Web App)   │         │  Database       │             │ │
│  │  │              │         │                 │             │ │
│  │  └──────┬───────┘         └─────────────────┘             │ │
│  │         │                                                   │ │
│  │         │ Managed Identity                                 │ │
│  │         │                                                   │ │
│  │         ▼                                                   │ │
│  │  ┌──────────────┐         ┌─────────────────┐             │ │
│  │  │              │         │                 │             │ │
│  │  │  Key Vault   │         │  Application    │             │ │
│  │  │  (Secrets)   │         │  Insights       │             │ │
│  │  │              │         │  (Monitoring)   │             │ │
│  │  └──────────────┘         └─────────────────┘             │ │
│  │                                                              │ │
│  │  Optional:                                                   │ │
│  │  ┌──────────────┐                                           │ │
│  │  │  Staging     │                                           │ │
│  │  │  Slot        │                                           │ │
│  │  └──────────────┘                                           │ │
│  └────────────────────────────────────────────────────────────┘ │
│                                                                   │
└─────────────────────────────────────────────────────────────────┘

External Users ──HTTPS──▶ App Service ──SQL──▶ Azure SQL Database
```

## Components

### 1. Azure App Service

**Purpose**: Hosts the web application with built-in scaling and management capabilities.

**Key Features**:
- Fully managed platform (PaaS)
- Built-in load balancing
- Auto-scaling capabilities
- Deployment slots for staging
- Custom domain and SSL support
- Integrated with Application Insights

**Configuration**:
- OS: Linux
- The Linux web app and its optional staging slot default to .NET 10 LTS.
- SKU: B1 (Basic) for dev, S1+ for production
- Always On: Enabled for production workloads
- HTTPS Only: Enforced

**Scaling**:
- Manual scale: Adjust instance count
- Auto-scale: Based on CPU, memory, or custom metrics
- Scale up: Change to higher tier for more resources

### 2. Azure SQL Database

**Purpose**: Provides a fully managed relational database service.

**Key Features**:
- Automatic backups (point-in-time restore)
- Built-in high availability
- Automatic patching and updates
- Elastic scaling options
- Advanced security features

**Configuration**:
- Version: 12.0 (latest)
- Collation: SQL_Latin1_General_CP1_CI_AS
- SKU: S0 (Standard) for dev, S1+ for production
- TLS: 1.2 minimum
- Azure AD authentication enabled

**Security**:
- Firewall rules configured
- Azure services access allowed
- Managed identity authentication supported
- Connection strings stored in Key Vault

### 3. Azure Key Vault

**Purpose**: Securely stores and manages secrets, keys, and certificates.

**Key Features**:
- Hardware security module (HSM) backed
- Access policies and RBAC
- Audit logging
- Soft delete and purge protection
- Integration with managed identities

**Configuration**:
- SKU: Standard
- Soft delete: 7 days retention
- Access: Managed identity from App Service

**Stored Secrets**:
- SQL connection strings
- API keys
- Application secrets
- Certificates

### 4. Application Insights

**Purpose**: Provides application performance monitoring and diagnostics.

**Key Features**:
- Real-time performance monitoring
- Request and dependency tracking
- Exception and error logging
- Custom metrics and events
- Application map and live metrics
- Smart detection and alerts

**Configuration**:
- Type: Web application
- Workspace-based (Log Analytics)
- Retention: 30 days default
- Sampling: Adaptive

**Monitored Metrics**:
- Request rate and response time
- Failed requests
- Server response time
- Dependency calls
- Custom telemetry

### 5. Log Analytics Workspace

**Purpose**: Centralized logging and analytics platform.

**Key Features**:
- Unified logging across services
- KQL query language
- Long-term retention
- Integration with Azure Monitor

**Configuration**:
- SKU: PerGB2018 (pay-as-you-go)
- Retention: 30-730 days configurable
- Data sources: Application Insights, App Service logs

## Data Flow

### Request Flow

1. **User Request**:
   - User sends HTTPS request to App Service
   - Request hits Azure load balancer
   - Routed to available App Service instance

2. **Application Processing**:
   - App Service processes request
   - Retrieves secrets from Key Vault (if needed)
   - Queries Azure SQL Database
   - Processes business logic

3. **Database Access**:
   - App Service connects to SQL Database
   - Uses managed identity or connection string
   - Executes queries and transactions
   - Returns data to application

4. **Response**:
   - Application generates response
   - Sends response back to user
   - Telemetry sent to Application Insights

### Monitoring Flow

1. **Telemetry Collection**:
   - App Service sends telemetry to Application Insights
   - SQL Database sends diagnostics to Log Analytics
   - Key Vault logs access attempts

2. **Analysis**:
   - Application Insights analyzes performance
   - Smart detection identifies anomalies
   - Alerts triggered on thresholds

3. **Visualization**:
   - Dashboards show real-time metrics
   - Application map shows dependencies
   - Logs available for troubleshooting

## Security Architecture

### Identity and Access

- **Managed Identity**: App Service uses system-assigned managed identity
- **Azure AD Integration**: SQL Server supports Azure AD authentication
- **Key Vault Access**: Granted via access policies to managed identity
- **RBAC**: Role-based access control for Azure resources

### Network Security

- **HTTPS Only**: All traffic encrypted in transit
- **SQL Firewall**: Restricts database access
- **Private Endpoints**: Optional for enhanced isolation
- **VNET Integration**: Optional for private connectivity

### Data Protection

- **Encryption at Rest**: All data encrypted by default
- **Encryption in Transit**: TLS 1.2+ enforced
- **Backup Encryption**: Automatic backups encrypted
- **Key Management**: Keys managed by Azure or customer

### Secrets Management

- **Key Vault**: Centralized secret storage
- **No Hardcoded Secrets**: All secrets retrieved at runtime
- **Access Logging**: All secret access audited
- **Rotation**: Supports automated secret rotation

## High Availability

### App Service

- **Built-in HA**: Multiple instances in availability zones
- **Load Balancing**: Automatic across instances
- **Health Checks**: Automatic instance replacement
- **SLA**: 99.95% for Standard tier and above

### SQL Database

- **Built-in HA**: Automatic replicas
- **Zone Redundancy**: Optional for higher availability
- **Automatic Failover**: Transparent to application
- **SLA**: 99.99% for Standard/Premium tiers

### Disaster Recovery

- **SQL Backups**: Automatic with point-in-time restore
- **Geo-Replication**: Optional for SQL Database
- **App Service Backup**: Manual or scheduled backups
- **Key Vault**: Soft delete and purge protection

## Scalability

### Vertical Scaling (Scale Up)

- **App Service**: Change to higher tier (B1 → S1 → P1v2)
- **SQL Database**: Change SKU (S0 → S1 → P1)
- **Downtime**: Minimal during scale operations

### Horizontal Scaling (Scale Out)

- **App Service**: Add more instances
- **Manual**: Set instance count
- **Auto-scale**: Based on metrics
- **Maximum**: Depends on tier (up to 30 instances)

### Database Scaling

- **Compute**: Scale DTUs or vCores
- **Storage**: Automatically grows
- **Read Replicas**: Optional for read-heavy workloads
- **Elastic Pools**: For multiple databases

## Deployment Architecture

### Deployment Slots

- **Production**: Main application slot
- **Staging**: Pre-production testing
- **Swap**: Zero-downtime deployment
- **Configuration**: Slot-specific settings

### CI/CD Integration

- **Source Control**: GitHub, Azure DevOps, Bitbucket
- **Build Pipeline**: Automated builds
- **Release Pipeline**: Automated deployments
- **Testing**: Integration and smoke tests

### Deployment Methods

- **ZIP Deploy**: Package deployment
- **Git Deploy**: Direct from repository
- **Container**: Docker container deployment
- **ARM/Bicep**: Infrastructure as code

## Monitoring and Observability

### Application Monitoring

- **Performance**: Response times, throughput
- **Availability**: Uptime and health checks
- **Errors**: Exception tracking and logging
- **Dependencies**: External service calls

### Infrastructure Monitoring

- **Resource Health**: Service health status
- **Metrics**: CPU, memory, disk, network
- **Logs**: Diagnostic and activity logs
- **Alerts**: Proactive notifications

### Custom Monitoring

- **Custom Metrics**: Business-specific KPIs
- **Custom Events**: User actions and flows
- **Dashboards**: Tailored visualizations
- **Workbooks**: Interactive reports

## Cost Optimization

### Development Environment

- **App Service**: B1 tier (~$13/month)
- **SQL Database**: Basic or S0 (~$5-15/month)
- **Scale Down**: Stop when not in use
- **Reserved Capacity**: Not recommended for dev

### Production Environment

- **App Service**: S1 or P1v2 tier
- **SQL Database**: S1 or P1 tier
- **Reserved Capacity**: 1-3 year commitment for savings
- **Auto-scale**: Scale down during off-hours

### Cost Monitoring

- **Cost Analysis**: Track spending by resource
- **Budgets**: Set spending limits
- **Alerts**: Notify on threshold breaches
- **Recommendations**: Azure Advisor suggestions

## Best Practices

### Application Design

- Use health check endpoints
- Implement retry logic for transient failures
- Use connection pooling for database
- Cache frequently accessed data
- Implement proper error handling

### Security

- Use managed identities instead of connection strings
- Store all secrets in Key Vault
- Enable Azure AD authentication
- Implement least privilege access
- Regular security reviews

### Performance

- Enable Application Insights profiling
- Monitor and optimize database queries
- Use CDN for static content
- Implement caching strategies
- Optimize application startup time

### Operations

- Use deployment slots for zero-downtime deployments
- Implement automated testing
- Set up monitoring and alerts
- Document runbooks for common issues
- Regular backup testing

## Limitations and Considerations

### App Service Limitations

- Cold start latency on lower tiers
- File system is not persistent (use Azure Storage)
- Limited customization compared to VMs
- Regional availability varies

### SQL Database Limitations

- Connection limits based on tier
- Query timeout limits
- Storage size limits per tier
- Backup retention limits

### Key Vault Limitations

- Request rate limits (throttling)
- Secret size limits (25 KB)
- Soft delete retention period
- Regional availability

## Future Enhancements

- **CDN Integration**: Add Azure CDN for static content
- **API Management**: Add API gateway layer
- **Redis Cache**: Add distributed caching
- **Private Endpoints**: Enhanced network isolation
- **Geo-Replication**: Multi-region deployment
- **Container Support**: Migrate to containerized deployment
- **Azure Front Door**: Global load balancing and WAF

## References

- [Azure App Service Documentation](https://docs.microsoft.com/azure/app-service/)
- [Azure SQL Database Documentation](https://docs.microsoft.com/azure/azure-sql/)
- [Azure Key Vault Documentation](https://docs.microsoft.com/azure/key-vault/)
- [Application Insights Documentation](https://docs.microsoft.com/azure/azure-monitor/app/app-insights-overview)
- [Azure Architecture Center](https://docs.microsoft.com/azure/architecture/)