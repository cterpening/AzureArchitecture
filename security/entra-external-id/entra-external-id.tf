# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = "eastus"
  tags     = local.tags
}

resource "azurerm_aadb2c_directory" "main" {
  country_code            = var.b2c_country_code
  data_residency_location = "United States"
  display_name            = var.b2c_display_name
  domain_name             = var.b2c_domain
  resource_group_name     = azurerm_resource_group.main.name
  sku_name                = "PremiumP1"
  tags                    = local.tags
}