# Network security module

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Create a four-tier VNet in an existing resource group with a dedicated NSG on every subnet. Both [Terraform](terraform/main.tf) and [Bicep](bicep/main.bicep) create web, application, data and management subnets. Each tier has its own ingress, egress and service-endpoint rules. Azure's built-in default NSG rules still apply at lower priority. [Rule definitions](terraform/rules.tf) · [Bicep testing guide](TESTING.md)

## Terraform

Use Terraform 1.11.0 or later and AzureRM 5.16.0. Configure the provider and its subscription ID in the calling root. When upgrading from 4.x, save the state and lock file and review a refreshed plan. Check that all four inline subnet IDs, CIDRs, NSG bindings and service names match the deployment. The enabled profile has 4, 4, 3 and 1 service endpoints on the web, app, data and management subnets respectively. The disabled profile supplies an empty list on every subnet. [AzureRM VNet schema](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/virtual_network)

A calling root can use this module block with a relative source path.

```hcl
provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
}

module "network_security" {
  source                = "./networking/network-security-module/terraform"
  resource_group_name   = var.resource_group_name
  location              = "eastus"
  vnet_name             = "vnet-app-dev-eastus"
  allow_internet_to_web = false
  tags                  = { Owner = "network-team", CostCenter = "IT-001" }
}
```

Run `terraform init` and `terraform plan` in that root. For a standalone root, configure the AzureRM provider locally and supply the [example variables](terraform/terraform.tfvars.example). The module attaches NSGs during VNet creation. The default permits HTTP and HTTPS from the internet to the web subnet, and disables management RDP unless a trusted address or CIDR is supplied. Specify non-overlapping subnet prefixes inside the chosen VNet address space. Use `log_analytics_workspace_id` to export NSG events and rule counters. Log ingestion and an existing DDoS plan can incur charges. Workloads, public IPs, gateways and a workspace are external to this module.

## Adopting existing infrastructure

For a Bicep-managed deployment, stop updating these resources through Bicep before adopting them. Match current names, CIDRs, rule settings, DNS, service endpoints, tags and any monitoring configuration. Import the VNet at `module.network_security.azurerm_virtual_network.main` and each NSG at `module.network_security.azurerm_network_security_group.tier["web"]` (repeat for `app`, `data`, and `management`). Subnets and rules are managed inline. Import each existing NSG diagnostic setting at the matching `azurerm_monitor_diagnostic_setting.nsg` key. Review the plan for any subnet, NSG or routing changes before applying.

Azure stopped creating new NSG flow logs in June 2025. Use `legacy_nsg_flow_logs` only to import and operate the existing web and data flow logs in their regional Network Watcher. Supply the existing watcher, storage and workspace details and import both existing resources at `azurerm_network_watcher_flow_log.existing["web"]` and `["data"]` inside the module. For new collection use VNet flow logs. [Microsoft retirement and migration guidance](https://learn.microsoft.com/azure/network-watcher/nsg-flow-logs-overview)

## Local validation

From this directory run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate` and `terraform -chdir=terraform test`. The mock plans exercise all four subnet bindings, restricted web ingress, RDP source selection, optional service endpoints, DDoS and diagnostic exports. To compare all 22 rules across Terraform and Bicep in both public-web and restricted modes, run `python tests/check_rule_parity.py --terraform terraform --bicep bicep --plugin-dir <provider-mirror>` with Bicep CLI 0.49.2 and Terraform 1.13.5. Actual traffic, DNS and Azure resource adoption require verification in the destination environment.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-networksecuritygroup 0.7.0](https://registry.terraform.io/modules/Azure/avm-res-network-networksecuritygroup/azurerm/0.7.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/network-security-module/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/network-security-group 0.5.4](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/network-security-group/0.5.4/avm/res/network/network-security-group).

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · eastus**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
