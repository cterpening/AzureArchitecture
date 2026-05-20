resource "azurerm_netapp_account" "main" {
  count = var.enable_anf ? 1 : 0

  name                = local.anf_account_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

resource "azurerm_netapp_pool" "main" {
  count = var.enable_anf ? 1 : 0

  name                = local.anf_pool_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_netapp_account.main[0].name
  service_level       = var.anf_service_level
  size_in_tb          = var.anf_pool_size_tib
  tags                = local.common_tags
}

resource "azurerm_netapp_volume" "sapmnt" {
  count = var.enable_anf ? 1 : 0

  name                = "vol-sapmnt-${local.sap_sid_lower}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_netapp_account.main[0].name
  pool_name           = azurerm_netapp_pool.main[0].name
  volume_path         = "sapmnt-${local.sap_sid_lower}"
  service_level       = var.anf_service_level
  subnet_id           = azurerm_subnet.anf.id
  protocols           = ["NFSv4.1"]
  storage_quota_in_gb = 100
  tags                = local.common_tags
}

resource "azurerm_netapp_volume" "hana_data" {
  count = var.enable_anf ? 1 : 0

  name                = "vol-hana-data-${local.sap_sid_lower}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_netapp_account.main[0].name
  pool_name           = azurerm_netapp_pool.main[0].name
  volume_path         = "hana-data-${local.sap_sid_lower}"
  service_level       = var.anf_service_level
  subnet_id           = azurerm_subnet.anf.id
  protocols           = ["NFSv4.1"]
  storage_quota_in_gb = var.hana_data_disk_size_gb
  tags                = local.common_tags
}

resource "azurerm_netapp_volume" "hana_log" {
  count = var.enable_anf ? 1 : 0

  name                = "vol-hana-log-${local.sap_sid_lower}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_netapp_account.main[0].name
  pool_name           = azurerm_netapp_pool.main[0].name
  volume_path         = "hana-log-${local.sap_sid_lower}"
  service_level       = var.anf_service_level
  subnet_id           = azurerm_subnet.anf.id
  protocols           = ["NFSv4.1"]
  storage_quota_in_gb = var.hana_log_disk_size_gb
  tags                = local.common_tags
}

resource "azurerm_netapp_volume" "hana_shared" {
  count = var.enable_anf ? 1 : 0

  name                = "vol-hana-shared-${local.sap_sid_lower}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_netapp_account.main[0].name
  pool_name           = azurerm_netapp_pool.main[0].name
  volume_path         = "hana-shared-${local.sap_sid_lower}"
  service_level       = var.anf_service_level
  subnet_id           = azurerm_subnet.anf.id
  protocols           = ["NFSv4.1"]
  storage_quota_in_gb = var.hana_shared_disk_size_gb
  tags                = local.common_tags
}
