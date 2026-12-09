# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "rg" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_communication_service" "acs" {
  name                = "acs-${local.prefix}"
  resource_group_name = azurerm_resource_group.rg.name
  data_location       = "United States"
  tags                = local.tags
}

module "email_email" {
  source  = "Azure/avm-res-communication-emailservice/azurerm"
  version = "0.4.0"

  name             = "email-${local.prefix}"
  tags             = local.tags
  parent_id        = azurerm_resource_group.rg.id
  location         = "global"
  data_location    = "United States"
  enable_telemetry = false
}

resource "azurerm_email_communication_service_domain" "domain" {
  name              = "AzureManagedDomain"
  email_service_id  = module.email_email.resource_id
  domain_management = "AzureManaged"
  tags              = local.tags
}

resource "azurerm_storage_account" "storage" {
  name                     = "st${replace(local.prefix, "-", "")}acs"
  resource_group_name      = azurerm_resource_group.rg.name
  location                 = local.location
  account_tier             = "Standard"
  account_replication_type = "LRS"

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

resource "azurerm_eventgrid_system_topic" "acs_events" {
  name                   = "evgt-${local.prefix}-acs"
  location               = "global"
  resource_group_name    = azurerm_resource_group.rg.name
  source_arm_resource_id = azurerm_communication_service.acs.id
  topic_type             = "Microsoft.Communication.CommunicationServices"
  tags                   = local.tags
}
