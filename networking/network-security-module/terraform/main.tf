terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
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

resource "azurerm_network_security_group" "tier" {
  for_each            = local.rules
  name                = "nsg-${var.workload_name}-${each.key == "management" ? "mgmt" : each.key}-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = local.tags

  dynamic "security_rule" {
    for_each = each.value
    content {
      name                       = security_rule.key
      priority                   = security_rule.value.priority
      direction                  = security_rule.value.direction
      access                     = security_rule.value.access
      protocol                   = security_rule.value.protocol
      source_port_range          = "*"
      source_address_prefix      = security_rule.value.source
      destination_address_prefix = security_rule.value.destination
      destination_port_range     = security_rule.value.port
    }
  }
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
      name             = "${subnet.key}-subnet"
      address_prefixes = [subnet.value]
      security_group   = azurerm_network_security_group.tier[subnet.key].id

      service_endpoint = [for service in local.service_endpoints[subnet.key] : {
        service            = service
        network_identifier = null
      } if var.enable_service_endpoints]
    }
  }
}

resource "azurerm_monitor_diagnostic_setting" "nsg" {
  for_each                   = var.log_analytics_workspace_id == null ? toset([]) : toset(keys(local.rules))
  name                       = "${azurerm_network_security_group.tier[each.key].name}-diagnostics"
  target_resource_id         = azurerm_network_security_group.tier[each.key].id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log { category = "NetworkSecurityGroupEvent" }
  enabled_log { category = "NetworkSecurityGroupRuleCounter" }
}
