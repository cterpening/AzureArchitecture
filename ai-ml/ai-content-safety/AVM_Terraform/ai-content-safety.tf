# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "rg" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "cognitive_content_safety" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                          = "cogs-${local.prefix}"
  location                      = local.location
  kind                          = "ContentSafety"
  sku_name                      = "S0"
  public_network_access_enabled = false
  tags                          = local.tags
  parent_id                     = azurerm_resource_group.rg.id
  managed_identities            = { system_assigned = true }
  enable_telemetry              = var.enable_avm_telemetry
}

resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-${local.prefix}"
  location            = local.location
  resource_group_name = azurerm_resource_group.rg.name
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "private_endpoint_subnet" {
  name                 = "snet-pe"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_private_endpoint" "cs_pe" {
  name                = "pe-${local.prefix}-cs"
  location            = local.location
  resource_group_name = azurerm_resource_group.rg.name
  subnet_id           = azurerm_subnet.private_endpoint_subnet.id

  private_service_connection {
    name                           = "psc-content-safety"
    private_connection_resource_id = module.cognitive_content_safety.resource_id
    subresource_names              = ["account"]
    is_manual_connection           = false
  }

  tags = local.tags
}

module "cognitive_openai" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                          = "oai-${local.prefix}"
  location                      = local.location
  kind                          = "OpenAI"
  sku_name                      = "S0"
  public_network_access_enabled = false
  tags                          = local.tags
  parent_id                     = azurerm_resource_group.rg.id
  managed_identities            = { system_assigned = true }
  enable_telemetry              = var.enable_avm_telemetry
}

resource "azurerm_cognitive_deployment" "gpt4o" {
  name                 = "gpt-4o"
  cognitive_account_id = module.cognitive_openai.resource_id

  model {
    format  = "OpenAI"
    name    = "gpt-4o"
    version = "2024-11-20" # rev B: pinned from 2024-05-13
  }

  sku {
    name     = "Standard"
    capacity = 10
  }
}
