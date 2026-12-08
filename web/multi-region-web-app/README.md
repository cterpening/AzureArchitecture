# Multi-Region Web Application on Azure

## Summary
This implementation provides a multi-region web application architecture on Azure based on Microsoft guidance for resilient App Service deployments. It deploys active-passive regional web application stacks with Traffic Manager-based failover, regional App Service plans and web apps, regional SQL databases, centralized monitoring, and deployment guidance for improving availability, failover readiness, and operational resilience.

## Source
- Browse Index: https://learn.microsoft.com/en-us/azure/architecture/browse/
- [Legacy source](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-service-web-app/multi-region) now redirects to the zone-redundant App Service baseline.
- [Current multi-region App Service guidance](https://learn.microsoft.com/en-us/azure/architecture/web-apps/guides/multi-region-app-service/multi-region-app-service) uses Azure Front Door for active-passive routing. This starter uses Traffic Manager instead.
- Source coverage: partial, DNS-failover variant only. It does not implement Front Door, WAF, private origins, or data failover.

## Classification
- Category: web
- Implementation Status: implemented
- Solution Slug: `multi-region-web-app`

## Architecture Overview
This solution implements a multi-region web pattern with the following components:

- **Azure Traffic Manager**: DNS-based routing and automatic failover between regions
- **Primary Region Web Stack**: App Service Plan, App Service, SQL Server, SQL Database, and Application Insights
- **Secondary Region Web Stack**: Matching regional stack for standby or failover operation
- **Shared Monitoring**: Log Analytics workspace and Application Insights instances for both regions
- **Managed Identity**: Identity enabled on each web app for secure access patterns
- **Optional Staging Slots**: Deployment slots for regional deployment validation
- **Configurable Failover**: Priority routing across primary and secondary endpoints

## Key Features
- Terraform and Bicep implementations for a resilient multi-region pattern
- Regional duplication of web and data resources
- Traffic Manager priority routing for automatic failover
- HTTPS-only App Service configuration in both regions
- Application Insights and Log Analytics observability
- Configurable SQL SKUs and App Service SKUs per deployment
- Optional staging slots in both regions
- Outputs for the routing DNS name, regional HTTPS endpoints, and database hosts

## Deployed Azure Resources

### Global Resources
- **Resource Group**
- **Traffic Manager Profile**
- **Log Analytics Workspace**

### Per-Region Resources
- **Application Insights**
- **App Service Plan**
- **Linux Web App**
- **Optional Deployment Slot**
- **SQL Server**
- **SQL Database**
- **SQL Firewall Rule**
- **Key Vault**

## Prerequisites
- Azure subscription with permissions to create web, SQL, monitoring, and DNS resources
- Terraform 1.5.0 or later OR Azure CLI with Bicep support
- Azure AD administrator object ID for SQL logical servers
- Non-production naming strategy for globally unique Key Vault and web app names
- Understanding of failover implications for application state and data replication strategy

## Architecture Components

### Traffic Management
Azure Traffic Manager provides DNS-based health probing and endpoint priority routing:
- Primary region endpoint serves production traffic during normal operation
- Secondary region endpoint receives traffic if the primary becomes unavailable
- DNS TTL and monitoring settings influence failover responsiveness

### Regional Web Tiers
Each region hosts an App Service plan and Linux web app:
- Same runtime and configuration in both regions
- Region-specific application settings
- Optional staging slot for deployment validation before swap

### Regional Data Tiers
Each region contains a SQL logical server and SQL database:
- Suitable for demonstrating regional alignment of data and app resources
- Intended to be extended with failover groups, replication, or application-specific data synchronization
- Azure AD admin support and SQL firewall rule for Azure service access included

### Secrets and Monitoring
- Key Vault in each region for secret storage and regional isolation
- Application Insights instance per region
- Shared Log Analytics workspace for centralized operations

## Configuration Options

### Terraform Variables
Key parameters in `variables.tf`:

```hcl
resource_prefix
primary_location
secondary_location
traffic_manager_profile_name
traffic_manager_dns_name
app_service_sku
database_sku
enable_staging_slot
sql_aad_admin_login
sql_aad_admin_object_id
tags
```

### Bicep Parameters
Equivalent parameters in `bicep/parameters.example.json`:

```json
{
  "resourcePrefix": "multiregionweb",
  "primaryLocation": "eastus",
  "secondaryLocation": "westus2",
  "trafficManagerDnsName": "tm-multiregionweb-prod",
  "enableStagingSlot": true
}
```

## Deployment Instructions

### Using Terraform

1. **Initialize Terraform**:
   ```bash
   cd web/multi-region-web-app
   terraform init
   ```

2. **Configure Variables**:
   ```bash
   copy terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your values
   ```

3. **Plan Deployment**:
   ```bash
   terraform plan -out=tfplan
   ```

4. **Apply Configuration**:
   ```bash
   terraform apply tfplan
   ```

### Using Bicep
See [bicep/README.md](bicep/README.md) for Bicep-specific deployment instructions.

## Post-Deployment Configuration

### Verify Traffic Manager
```bash
az network traffic-manager profile show \
  --resource-group <rg-name> \
  --name <traffic-manager-profile>
```

### Check Regional Web Apps
```bash
az webapp list --resource-group <rg-name> --output table
```

### Test DNS Failover
```bash
nslookup <traffic-manager-dns>.trafficmanager.net
curl --fail https://<regional-app-hostname>/health
```

Deploy the application and its readiness route in both regions before interpreting probe health. Traffic Manager is DNS only. Neither template configures a hostname or TLS certificate binding for the Traffic Manager name. Test the regional HTTPS endpoints first; for a client-facing HTTPS failover name, [configure a shared custom hostname](https://learn.microsoft.com/en-us/azure/app-service/web-sites-traffic-manager-custom-domain-name) and its certificate binding on both apps, then test that name.

### Review Regional SQL Servers
```bash
az sql server list --resource-group <rg-name> --output table
```

## Security Considerations
- Enforce HTTPS-only on all web apps
- Use managed identities instead of embedded credentials
- Configure SQL Azure AD administrators explicitly
- Terraform generates SQL admin passwords, puts connection strings in Key Vault and grants the main apps secret access, but credentials still appear in Terraform state. Protect the backend. Bicep takes a secure SQL password parameter and creates vaults without corresponding secret or access-policy setup.
- The SQL `AllowAzureServices` rule is broad, not a private or subscription-scoped allowlist. Replace it with an intentional access design before production.
- Consider private endpoints and VNet integration for stronger isolation
- Add Web Application Firewall and Front Door if internet-facing production hardening is required

## Operational Considerations
- Traffic Manager provides DNS failover, not instant connection failover
- Application state should be externalized to resilient shared or replicated data stores
- Regional data consistency strategy must be defined for real production use
- Health probe path should reflect meaningful application readiness
- Run failover exercises regularly to validate DNS, app readiness, and data assumptions

## Offline verification

Run `terraform init -backend=false`, `terraform validate`, and `terraform test` (Terraform 1.7+ for mock providers). The tests use mock plans for default routing, monitoring off with staging kept, and staging off. Run `python bicep/tests/validate.py` with the standalone Bicep CLI on PATH. The Bicep check compiles the documented entry point, `bicep/main.bicep`, and inspects its template. These checks do not deploy to Azure or prove live TLS, regional failover, data recovery, or parity across formats. Bicep always provisions its monitoring workspace and Application Insights; it does not add Terraform's App Service diagnostic settings.

## Cost Considerations
- Cost is approximately doubled versus a single-region deployment because app and data tiers exist in both regions
- Traffic Manager adds low overhead compared to regional application resources
- Log Analytics and Application Insights ingestion costs scale with usage
- Staging slots and higher SKUs increase baseline spend

## Known Gaps
- The default .NET 8 runtime reached end of upstream support on November 10, 2026 ([Microsoft .NET support policy](https://dotnet.microsoft.com/en-us/platform/support/policy/dotnet-core)). Treat this as a reference starter until a supported runtime is validated in both App Service and the Terraform provider, then updated in both implementations.
- SQL failover groups and geo-replication are not included by default
- No Front Door or Application Gateway WAF layer is included
- No shared distributed cache or session store is included
- No CI/CD automation is included for coordinated multi-region rollout
- No private networking is configured by default

## Next Steps
- Add SQL failover groups or geo-replication
- Add Azure Front Door with WAF for global HTTP routing
- Introduce shared distributed cache and externalized session state
- Add deployment automation with staged regional rollout
- Add synthetic monitoring and failover runbooks
