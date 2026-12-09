terraform {
  required_version = ">= 1.12, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.58.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.9.1"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "= 0.14.2"
    }
  }
}

locals {
  tags = merge({
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
    }, var.tags, {
    Environment  = var.environment
    Workload     = var.workload_name
    ManagedBy    = "Terraform"
    CAFCompliant = "true"
  })
  service_endpoints = {
    web        = ["Microsoft.Storage", "Microsoft.KeyVault", "Microsoft.ServiceBus", "Microsoft.EventHub"]
    app        = ["Microsoft.Storage", "Microsoft.Sql", "Microsoft.KeyVault", "Microsoft.ServiceBus"]
    data       = ["Microsoft.Storage", "Microsoft.Sql", "Microsoft.KeyVault"]
    management = ["Microsoft.KeyVault"]
  }
}

module "nsg_tier" {
  source  = "Azure/avm-res-network-networksecuritygroup/azurerm"
  version = "0.7.0"

  for_each  = local.rules
  name      = "nsg-${var.workload_name}-${each.key == "management" ? "mgmt" : each.key}-${var.environment}"
  location  = var.location
  tags      = local.tags
  parent_id = data.azurerm_resource_group.network.id
  security_rules = { for rule_name, rule in each.value : rule_name => {

    name                       = rule_name
    priority                   = rule.priority
    direction                  = rule.direction
    access                     = rule.access
    protocol                   = rule.protocol
    source_port_range          = "*"
    source_address_prefix      = rule.source
    destination_address_prefix = rule.destination
    destination_port_range     = rule.port

  } }
  enable_telemetry = false
}

resource "azurerm_virtual_network" "main" {
  name                = var.vnet_name
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = [var.vnet_address_space]
  dns_servers         = var.custom_dns_servers
  tags                = local.tags

  dynamic "ddos_protection_plan" {
    for_each = var.ddos_protection_plan_id == null ? [] : [var.ddos_protection_plan_id]
    content {
      enable = true
      id     = ddos_protection_plan.value
    }
  }

  dynamic "subnet" {
    for_each = var.subnet_prefixes
    content {
      name              = "${subnet.key}-subnet"
      address_prefixes  = [subnet.value]
      security_group    = module.nsg_tier[subnet.key].resource_id
      service_endpoints = var.enable_service_endpoints ? local.service_endpoints[subnet.key] : []
    }
  }
}

resource "azurerm_monitor_diagnostic_setting" "nsg" {
  for_each                   = var.log_analytics_workspace_id == null ? toset([]) : toset(keys(local.rules))
  name                       = "${module.nsg_tier[each.key].name}-diagnostics"
  target_resource_id         = module.nsg_tier[each.key].resource_id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log { category = "NetworkSecurityGroupEvent" }
  enabled_log { category = "NetworkSecurityGroupRuleCounter" }
}

data "azurerm_resource_group" "network" {
  name = var.resource_group_name
}
