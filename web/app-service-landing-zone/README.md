# Azure App Service Landing Zone

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

> **Source**: [Azure Architecture Center — App Service baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant)
> **Category**: Web
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

Deploys an **Azure App Service landing zone** — Linux App Service Plan (P1v3) with VNet integration, managed identity, Key Vault integration, Application Insights, and diagnostic logging.

## Scope and readiness

This is **partial coverage** of the linked Microsoft baseline. Both templates have App Service VNet integration for outbound traffic. Neither provisions Application Gateway with WAF, an App Service private endpoint for ingress, a private Azure SQL connection, or zone redundancy. Do not use this configuration as a private-only or zone-resilient deployment as written.

Both entry points select Node.js 24 LTS on one Linux app. Terraform sets `node_version = "24-lts"` and Bicep emits `NODE|24-lts` in the site's `linuxFxVersion`. Neither creates a staging slot. Before deploying, check the runtime list for your target cloud with `az webapp list-runtimes --os linux` and check plan availability and quota in the intended region. [AzureRM 4.58 release](https://github.com/hashicorp/terraform-provider-azurerm/releases/tag/v4.58.0) · [Microsoft App Service runtime example](https://learn.microsoft.com/en-us/azure/app-service/provision-resource-bicep)

## Resources Deployed

- App Service Plan (Linux, P1v3)
- Linux Web App (Node.js 24 LTS, VNet-integrated, HTTPS-only)
- VNet with app subnet delegated to Microsoft.Web/serverFarms
- Key Vault (RBAC, purge protection)
- Application Insights + Log Analytics
- User-assigned managed identity

## CAF Compliance

- **Naming**: `asp-`, `app-`, `kv-`, `log-`, `appi-`, `id-`, `vnet-`
- **Tagging**: 6 mandatory CAF tags
- **Network**: VNet integration, HTTPS-only
- **Monitoring**: Both formats provision Application Insights and Log Analytics. Terraform can disable its diagnostic settings and monitoring resources without removing the app identity or its Key Vault grant. Bicep deploys Application Insights and Log Analytics but does not configure the App Service diagnostic setting or Key Vault Secrets User grant.

## Entry points and offline checks

| | Entry point | Sample inputs | Check from this directory |
| --- | --- | --- | --- |
| Terraform | [Root module](terraform/main.tf) and [Linux app](terraform/app-service-landing-zone.tf) | [Example variables](terraform/terraform.tfvars.example) | `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate`, then `terraform -chdir=terraform test` |
| Bicep | [Group-scoped template](bicep/main.bicep) | [Example parameters](bicep/main.bicepparam) | `python bicep/tests/validate.py` with Bicep CLI on PATH, or pass `--bicep <executable>` |

Terraform's configuration declares CLI 1.3.0 or newer. Mock providers require 1.7+, and this suite's plan-time subnet ID override requires 1.11+. The mock plans cover the default and monitoring-disabled app. The Bicep checks compile the template and example parameters and inspect the Linux runtime, plan SKU, HTTPS, identity and subnet dependencies. Cloud-specific policies, runtime availability and application startup require separate verification.

## Preview and cleanup

Terraform creates a resource group in East US 2 by default. Bicep uses an existing group and defaults to its location. For a real preview, authenticate to the intended subscription. Terraform needs permission to read the target resources and may need subscription-level provider registration rights. Set `ARM_SUBSCRIPTION_ID` for AzureRM 4.x. Where providers are centrally registered, have the administrator register the required namespaces and use `ARM_RESOURCE_PROVIDER_REGISTRATIONS=none`. Before upgrading existing state from 3.x, back it up, run `terraform -chdir=terraform init -upgrade` with the same backend and workspace, then review `terraform -chdir=terraform plan` with the deployment's existing variable values. The existing identity state move is preserved. For a new isolated preview, customize the example and use `terraform -chdir=terraform plan -var-file=terraform.tfvars.example`. [AzureRM 4 upgrade guide](https://registry.terraform.io/providers/hashicorp/azurerm/4.58.0/docs/guides/4.0-upgrade-guide)

For Bicep, run `az deployment group what-if --resource-group <dedicated-test-group> --parameters bicep/main.bicepparam`. Both formats default to a billable P1v3 plan and monitoring. The Bicep example selects the larger P2v3 SKU to exercise the override.

After a separately authorized test deployment, review `terraform -chdir=terraform plan -destroy` using the same backend, workspace and variable values as that deployment before destroying Terraform resources. For Bicep, check the dedicated test group's contents before deleting that group. Both templates enable Key Vault purge protection with 90-day retention, which can prevent immediate name reuse.

## References

- [App Service baseline](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant)
- [VNet integration](https://learn.microsoft.com/en-us/azure/app-service/overview-vnet-integration)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/app-service-landing-zone/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-web-site 0.25.1](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $3.72 | $113.15 | $1,357.80 |
| Including example usage | $4.17 | $126.98 | $1,523.76 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
