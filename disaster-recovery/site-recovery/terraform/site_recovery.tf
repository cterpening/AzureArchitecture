# Azure Site Recovery — Primary + DR Recovery Services Vaults

# Primary resource group
resource "azurerm_resource_group" "dr" {
  name     = local.dr_resource_group_name
  location = var.dr_location
  tags     = local.tags
}

# Primary Recovery Services Vault
resource "azurerm_recovery_services_vault" "primary" {
  name                = local.vault_name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "Standard"
  soft_delete_enabled = true

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

# DR (secondary region) Recovery Services Vault
resource "azurerm_recovery_services_vault" "dr" {
  name                = local.dr_vault_name
  resource_group_name = azurerm_resource_group.dr.name
  location            = azurerm_resource_group.dr.location
  sku                 = "Standard"
  soft_delete_enabled = true

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}
