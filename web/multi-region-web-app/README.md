# Multi-Region Web Application on Azure

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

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
- Terraform 1.5.0 or later for the root module, or Azure CLI with Bicep support for the group-scoped template. Terraform mock tests require CLI 1.7 or later.
- For an authenticated Terraform preview with AzureRM 4.58.0, set `ARM_SUBSCRIPTION_ID` to the target subscription. The provider uses its legacy registration set by default. Where an administrator has already registered the required namespaces, set `ARM_RESOURCE_PROVIDER_REGISTRATIONS=none`. [AzureRM 4 upgrade guide](https://registry.terraform.io/providers/hashicorp/azurerm/4.58.0/docs/guides/4.0-upgrade-guide)
- Azure AD administrator object ID for SQL logical servers
- For a new deployment, choose a short, unique alphanumeric prefix (seven characters or fewer). With the example prefix `multiregionweb`, the secondary vault name loses its unique suffix at the 24-character limit and the Bicep secondary app name can exceed the 40-character limit for sites with slots. Preserve existing naming inputs during a provider upgrade.
- Understanding of failover implications for application state and data replication strategy

## Architecture Components

### Traffic Management
Azure Traffic Manager provides DNS-based health probing and endpoint priority routing:
- Primary region endpoint serves production traffic during normal operation
- Secondary region endpoint receives traffic if the primary becomes unavailable
- DNS TTL and monitoring settings influence failover responsiveness

### Regional Web Tiers
Each region hosts an App Service plan and Linux web app:
- Both Linux apps and their optional staging slots default to .NET 10. Terraform uses `dotnet_version = "10.0"`. Bicep emits `DOTNETCORE|10.0`. Both support a runtime override. [Microsoft App Service Linux runtime identifiers](https://learn.microsoft.com/en-us/azure/devops/pipelines/tasks/reference/azure-web-app-v1?view=azure-pipelines)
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
Key parameters in `terraform/variables.tf`:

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

The [Terraform root](terraform/main.tf) and [regional app and slot definitions](terraform/app-service.tf) use the [example variables](terraform/terraform.tfvars.example). The [Bicep entry point](bicep/main.bicep) targets an existing resource group and uses the [example parameters](bicep/parameters.example.json). Replace the example identity, password and naming values before an authenticated preview. Check the Linux runtime list for the target cloud (`az webapp list-runtimes --os linux`) and App Service SKU availability and quota in both regions.

When upgrading an existing Terraform deployment from AzureRM 3.x, back up the state, select the same backend and workspace, and run `terraform -chdir=terraform init -upgrade`. Review `terraform -chdir=terraform plan` using the deployment's existing inputs. Explicit runtime inputs take precedence over the new default. Check the application and its dependencies for .NET 10 compatibility before changing the runtime. [AzureRM Linux app and slot runtime support](https://github.com/hashicorp/terraform-provider-azurerm/releases/tag/v4.54.0)

### Using Terraform

1. **Initialize Terraform**:
   ```bash
   cd web/multi-region-web-app
   terraform -chdir=terraform init
   ```

2. **Configure Variables**:
   ```bash
   copy terraform/terraform.tfvars.example terraform/terraform.tfvars
   # Edit terraform.tfvars with your values
   ```

3. **Plan Deployment**:
   ```bash
   terraform -chdir=terraform plan -out=tfplan
   ```

4. **Apply Configuration**:
   ```bash
   terraform -chdir=terraform apply tfplan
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

From the starter directory, run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate`, and `terraform -chdir=terraform test`. The mock plans check the default runtime on both apps and slots, routing, and monitoring and staging opt-outs. Run `python bicep/tests/validate.py` with Bicep CLI on PATH, or pass `--bicep <executable>`. It checks the group-scoped template and sample, including the runtime on both regional loops and the staging condition. Bicep always provisions its workspace and Application Insights. Only Terraform configures App Service diagnostic settings. The other Bicep fragments in this directory are outside the supported entry point.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · Global, eastus, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.26 | $159.91 | $1,918.89 |
| Including example usage | $5.64 | $171.47 | $2,057.61 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->

- The defaults provision two S1 App Service plans, two S0 SQL databases, Traffic Manager and monitoring. For Terraform lab cleanup, review `terraform -chdir=terraform plan -destroy` in the same backend and workspace with the original inputs before destroying dedicated test resources. Bicep cleanup is described in the [deployment guide](bicep/README.md).
- Cost is approximately doubled versus a single-region deployment because app and data tiers exist in both regions
- Traffic Manager adds low overhead compared to regional application resources
- Log Analytics and Application Insights ingestion costs scale with usage
- Staging slots share their App Service plan and have no separate slot charge. They require a Standard or higher supported tier. Disable staging when selecting a Basic SKU. [App Service staging slots](https://learn.microsoft.com/en-us/azure/app-service/deploy-staging-slots)

## Known Gaps
- The offline tests verify the requested runtime configuration. Runtime availability in a specific region, application startup, TLS bindings and end-to-end failover require separate verification. Older explicit runtime inputs need a support review. [Microsoft .NET support policy](https://dotnet.microsoft.com/en-us/platform/support/policy/dotnet-core)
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

## Existing Terraform Key Vault policies

The deployer and app each have a standalone Terraform access policy. Terraform waits for the deployer's secret-write policy before creating the SQL connection secret. Fresh deployments create these policies automatically.

For existing deployments, back up state and identify the actual vault ARM ID and object ID of the deployment principal. Import the policy that the old template created inline before applying the upgrade. The new configuration omits the inline policy argument so AzureRM can preserve the existing policy during adoption. Leave the existing app policy in state. Perform the adoption as the principal named by the old inline grant. A different signed-in principal changes the configured object ID and can replace the imported grant.

Use the matching vault ID for each region.

```text
terraform -chdir=terraform import 'azurerm_key_vault_access_policy.deployer["primary"]' "<primary-vault-id>/objectId/<deployer-object-id>"
terraform -chdir=terraform import 'azurerm_key_vault_access_policy.deployer["secondary"]' "<secondary-vault-id>/objectId/<deployer-object-id>"
```

Review the plan for unexpected changes to existing principals or permissions before applying. [AzureRM Key Vault access policy import](https://registry.terraform.io/providers/hashicorp/azurerm/4.58.0/docs/resources/key_vault_access_policy#import)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 5 mock plans run locally. The workload uses [avm-res-sql-server 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-sql-server/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/multi-region-web-app/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
