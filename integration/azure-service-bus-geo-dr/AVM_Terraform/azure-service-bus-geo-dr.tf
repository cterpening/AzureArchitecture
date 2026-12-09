# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "primary" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_resource_group" "secondary" {
  name     = "${local.resource_group_name}-secondary"
  location = "westus2"
  tags     = local.tags
}

module "namespace_primary" {
  source  = "Azure/avm-res-servicebus-namespace/azurerm"
  version = "0.5.0"

  name                = "sbns-primary-${var.environment}"
  location            = azurerm_resource_group.primary.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.primary.name
  managed_identities  = { system_assigned = true }
  network_rule_config = { default_action = "Allow", trusted_services_allowed = false }
  sku                 = "Premium"
  capacity            = 1
  enable_telemetry    = false
}

module "namespace_secondary" {
  source  = "Azure/avm-res-servicebus-namespace/azurerm"
  version = "0.5.0"

  name                = "sbns-secondary-${var.environment}"
  location            = azurerm_resource_group.secondary.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.secondary.name
  managed_identities  = { system_assigned = true }
  network_rule_config = { default_action = "Allow", trusted_services_allowed = false }
  sku                 = "Premium"
  capacity            = 1
  enable_telemetry    = false
}

resource "azurerm_servicebus_namespace_disaster_recovery_config" "main" {
  name                 = "sbdr-${var.environment}"
  primary_namespace_id = module.namespace_primary.resource_id
  partner_namespace_id = module.namespace_secondary.resource_id
}
