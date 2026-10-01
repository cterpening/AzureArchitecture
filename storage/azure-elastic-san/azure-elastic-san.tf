# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_elastic_san" "main" {
  name                = "esan-${var.workload}-${local.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  base_size_in_tib    = 1
  sku {
    name = "Premium_LRS"
  }
  tags = local.tags
}

resource "azurerm_elastic_san_volume_group" "main" {
  name            = "esan-vg-${local.environment}"
  elastic_san_id  = azurerm_elastic_san.main.id
  encryption_type = "EncryptionAtRestWithPlatformKey"
}

resource "azurerm_elastic_san_volume" "main" {
  name            = "esan-vol-${local.environment}"
  volume_group_id = azurerm_elastic_san_volume_group.main.id
  size_in_gib     = 256
}