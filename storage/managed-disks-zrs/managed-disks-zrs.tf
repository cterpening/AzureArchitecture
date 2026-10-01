# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_managed_disk" "zrs_os" {
  name                 = "disk-os-zrs-${local.environment}"
  resource_group_name  = azurerm_resource_group.main.name
  location             = azurerm_resource_group.main.location
  storage_account_type = "Premium_ZRS"
  create_option        = "Empty"
  disk_size_gb         = 128
  zone                 = null
  tags                 = local.tags
}

resource "azurerm_managed_disk" "zrs_data" {
  name                 = "disk-data-zrs-${local.environment}"
  resource_group_name  = azurerm_resource_group.main.name
  location             = azurerm_resource_group.main.location
  storage_account_type = "Premium_ZRS"
  create_option        = "Empty"
  disk_size_gb         = 512
  zone                 = null
  tags                 = local.tags
}