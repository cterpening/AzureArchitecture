# Basic Web Application on Azure

This starter contains Terraform and Bicep implementations of a basic Linux App Service web app, backed by Azure SQL Database and Key Vault. It provisions infrastructure only: no application, schema, or health endpoint is included.

- Microsoft reference: [Basic web application](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-service-web-app/basic-web-app)
- Terraform: [entry point](main.tf) and [example inputs](terraform.tfvars.example)
- Bicep: [entry point](bicep/main.bicep), [example parameters](bicep/parameters.example.json), and [deployment notes](bicep/README.md)
- Verification: the Bicep build and regression checks pass offline. Terraform validation and both mock plans also pass. Neither suite deploys to Azure.

## Defaults and prerequisites

| Area | Terraform | Bicep |
|---|---|---|
| Resource group | Creates and manages the group, even if a name is supplied | Targets an existing resource group |
| App Service and SQL | App Service B1 and SQL Database S0 | App Service B1 and SQL Database S0 |
| Staging slot | Off by default; choose a plan tier that supports slots before enabling | Off by default; same tier prerequisite |
| SQL administrator | Generates a SQL password; requires a Microsoft Entra administrator login and object ID | Requires a secure SQL password parameter and a Microsoft Entra administrator login and object ID |
| Monitoring | Enabled by default; can be disabled | Provisions Log Analytics and Application Insights |

Use an isolated subscription or resource group and an identity permitted to create the listed resources. Don't commit password values or Terraform state. Store state securely because it can hold secrets. Supply Bicep's password through a secure parameter mechanism rather than writing a real value into the checked-in sample.

## Security boundary

The web app is HTTPS-only, but this is **not a private-network starter**. Both variants currently create the Azure SQL “Allow Azure services” firewall rule. It is broader than limiting access to this web app, and neither variant creates a SQL private endpoint. Don't deploy this configuration as-is for a private-only or regulated workload. It also does not configure autoscale or disaster recovery.

## Preview, cost, and cleanup

Run a Terraform plan with your chosen inputs or an Azure Resource Manager what-if for Bicep before deployment. The App Service plan, SQL database, and monitoring ingestion can incur charges with the default inputs. Review the planned resources and configuration before applying.

For Terraform, preview destruction using the lab's original state and inputs. This starter manages the entire resource group; don't put unrelated resources in it. The configuration also enables purging its soft-deleted Key Vault on destroy. For Bicep, delete the resource group only if it is dedicated to this lab; otherwise identify and remove only the resources created for the lab.

## Offline checks

For Terraform, run `terraform init -backend=false`, `terraform validate`, and `terraform test`. The plans use mock providers to cover B1/S0, HTTPS, staging opt-in, and disabling all monitoring without leaving Application Insights references. Tested with Terraform 1.13.5 and AzureRM 4.58.0.

Run `python3 bicep/tests/validate.py` from this starter with Bicep CLI on your path.

Apply the [starter validation checklist](../../STARTER_VALIDATION.md). Cover the shared default SKUs, HTTPS-only settings, and staging-slot opt-in in both formats. Record the SQL firewall posture and monitoring differences explicitly; don't treat the existing broad rule as a required security invariant.

## Runtime upgrade

The Linux app, staging slot and sample application use .NET 10 LTS. Update your Terraform lock with `terraform init -upgrade` in a reviewed checkout when moving from AzureRM 3.x. Supply the target subscription ID and review the plan for existing apps and Key Vault policies before applying. Deploy matching application binaries when switching the host runtime. [Azure App Service .NET guidance](https://learn.microsoft.com/azure/app-service/configure-language-dotnetcore)

## Existing Terraform Key Vault policies

The deployer and app each have a standalone Terraform access policy. Terraform waits for the deployer's secret-write policy before creating the SQL connection secret. Fresh deployments create these policies automatically.

For existing deployments, back up state and identify the actual vault ARM ID and object ID of the deployment principal. Import the policy that the old template created inline before applying the upgrade. The new configuration omits the inline policy argument so AzureRM can preserve the existing policy during adoption. Leave the existing app policy in state.

```text
terraform import azurerm_key_vault_access_policy.deployer "<vault-id>/objectId/<deployer-object-id>"
```

Review the plan for unexpected changes to existing principals or permissions before applying. [AzureRM Key Vault access policy import](https://registry.terraform.io/providers/hashicorp/azurerm/4.58.0/docs/resources/key_vault_access_policy#import)
