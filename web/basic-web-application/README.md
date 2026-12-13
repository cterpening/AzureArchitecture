# Basic Web Application on Azure

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

This starter contains Terraform and Bicep implementations of a basic Linux App Service web app, backed by Azure SQL Database and Key Vault. Deploy the bundled .NET sample separately to serve its home page, `/health` endpoint and optional SQL items API. [Sample application](examples/README.md)

The [on-premises private access deployment](private-onprem/) connects a multitenant App Service and its private data dependencies to an existing hybrid network.

- Microsoft reference: [Basic web application](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-service-web-app/basic-web-app)
- Terraform: [entry point](terraform/main.tf) and [example inputs](terraform/terraform.tfvars.example)
- Bicep: [entry point](bicep/main.bicep), [example parameters](bicep/parameters.example.json), and [deployment notes](bicep/README.md)
- Verification: the Bicep build and regression checks pass offline. Terraform validation and the native mock plans also pass. Neither suite deploys to Azure.

## Defaults and prerequisites

| Area | Terraform | Bicep |
|---|---|---|
| Resource group | Creates and manages the group, even if a name is supplied | Targets an existing resource group |
| App Service and SQL | App Service B1 and SQL Database S0 | App Service B1 and SQL Database S0 |
| Staging slot | Off by default; choose a plan tier that supports slots before enabling | Off by default; same tier prerequisite |
| SQL administrator | Generates a SQL password; requires a Microsoft Entra administrator login and object ID | Requires a secure SQL password parameter and a Microsoft Entra administrator login and object ID |
| Monitoring | Enabled by default; can be disabled | Provisions Log Analytics and Application Insights |

Use an isolated subscription or resource group and an identity permitted to create the listed resources. Don't commit password values or Terraform state. Store state securely because it can hold secrets. Supply Bicep's password through a secure parameter mechanism rather than writing a real value into the checked-in sample.

## Connect the sample to SQL

Each environment accepts a versionless Key Vault secret URI containing an application-specific SQL connection string. Supply `production_sql_secret_uri` in Terraform or `productionSqlSecretUri` in Bicep. To use the items API in staging, enable the slot on a supported plan tier and supply its own `staging_sql_secret_uri` or `stagingSqlSecretUri`. App Service exposes each reference to .NET as `DefaultConnection` and keeps its configured value with that slot during swaps.

First deploy the identities, then grant each identity permission to read its application secret in the chosen vault. The outputs expose the production and staging principal IDs. Apply the URI settings after the grants take effect. Use a database principal scoped to the application's database. The starter's separately stored `SqlConnectionString` contains the SQL server administrator credential. For existing apps, carry forward other configured connection strings and sticky settings when reviewing the deployment plan. [App Service Key Vault access and reference refresh](https://learn.microsoft.com/azure/app-service/app-service-key-vault-references)

With the URI omitted, the sample serves its home and health endpoints and returns HTTP 503 on the items API. The health check reports process availability. Use an items request against the intended database to verify SQL access.

## Security boundary

The web app is HTTPS-only, but this is **not a private-network starter**. Both variants currently create the Azure SQL “Allow Azure services” firewall rule. It is broader than limiting access to this web app, and neither variant creates a SQL private endpoint. Don't deploy this configuration as-is for a private-only or regulated workload. It also does not configure autoscale or disaster recovery.

## Preview, cost, and cleanup

Run a Terraform plan with your chosen inputs or an Azure Resource Manager what-if for Bicep before deployment. The App Service plan, SQL database, and monitoring ingestion can incur charges with the default inputs. Review the planned resources and configuration before applying.

For Terraform, preview destruction using the lab's original state and inputs. This starter manages the entire resource group; don't put unrelated resources in it. The configuration also enables purging its soft-deleted Key Vault on destroy. For Bicep, delete the resource group only if it is dedicated to this lab; otherwise identify and remove only the resources created for the lab.

## Offline checks

For Terraform, run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate`, and `terraform -chdir=terraform test`. The mock plans cover B1/S0, HTTPS, staging opt-in, monitoring opt-out, and independent slot-sticky Key Vault references. Tested with Terraform 1.13.5 and AzureRM 4.58.0.

Run `python3 bicep/tests/validate.py` from this starter with Bicep CLI on your path.

Apply the [starter validation checklist](../../STARTER_VALIDATION.md). Cover the shared default SKUs, HTTPS-only settings, and staging-slot opt-in in both formats. Record the SQL firewall posture and monitoring differences explicitly; don't treat the existing broad rule as a required security invariant.

## Runtime upgrade

The Linux app, staging slot and sample application use .NET 10 LTS. Update your Terraform lock with `terraform -chdir=terraform init -upgrade` in a reviewed checkout when moving from AzureRM 3.x. Supply the target subscription ID and review the plan for existing apps and Key Vault policies before applying. Deploy matching application binaries when switching the host runtime. [Azure App Service .NET guidance](https://learn.microsoft.com/azure/app-service/configure-language-dotnetcore)

## Existing Terraform Key Vault policies

The deployer and app each have a standalone Terraform access policy. Terraform waits for the deployer's secret-write policy before creating the SQL connection secret. Fresh deployments create these policies automatically.

For existing deployments, back up state and identify the actual vault ARM ID and object ID of the deployment principal. Import the policy that the old template created inline before applying the upgrade. The new configuration omits the inline policy argument so AzureRM can preserve the existing policy during adoption. Leave the existing app policy in state. Perform the adoption as the principal named by the old inline grant. A different signed-in principal changes the configured object ID and can replace the imported grant.

```text
terraform -chdir=terraform import azurerm_key_vault_access_policy.deployer "<vault-id>/objectId/<deployer-object-id>"
```

Review the plan for unexpected changes to existing principals or permissions before applying. [AzureRM Key Vault access policy import](https://registry.terraform.io/providers/hashicorp/azurerm/4.58.0/docs/resources/key_vault_access_policy#import)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-res-sql-server 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-sql-server/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/basic-web-application/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.89 | $27.13 | $325.54 |
| Including example usage | $1.27 | $38.66 | $463.90 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
