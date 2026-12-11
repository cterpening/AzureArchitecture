variable "teamcenter_fsc" {
  description = "Optional private Windows Teamcenter FSC file volume and same-region replica in an existing AD-connected ANF account."
  type = object({
    resource_group = string, account = string, location = string, subnet_id = string, prefix = string,
    primary_zone   = string, replica_zone = string, primary_pool = string, replica_pool = string, quota_gib = number
  })
  default = null
  validation {
    condition = var.teamcenter_fsc == null ? true : (
      contains(["1", "2", "3"], var.teamcenter_fsc.primary_zone) &&
      contains(["1", "2", "3"], var.teamcenter_fsc.replica_zone) &&
      var.teamcenter_fsc.primary_zone != var.teamcenter_fsc.replica_zone &&
      can(regex("^[a-z][a-z0-9-]{1,35}$", var.teamcenter_fsc.prefix)) &&
      var.teamcenter_fsc.quota_gib >= 100 && var.teamcenter_fsc.quota_gib <= 102400 &&
      floor(var.teamcenter_fsc.quota_gib) == var.teamcenter_fsc.quota_gib
    )
    error_message = "Choose two distinct availability zones, a short lowercase volume prefix and an integer quota of 100–102400 GiB."
  }
}

resource "azurerm_netapp_volume" "fsc_primary" {
  count                            = var.teamcenter_fsc == null ? 0 : 1
  name                             = "${var.teamcenter_fsc.prefix}-primary"
  volume_path                      = "${var.teamcenter_fsc.prefix}-primary"
  location                         = var.teamcenter_fsc.location
  resource_group_name              = var.teamcenter_fsc.resource_group
  account_name                     = var.teamcenter_fsc.account
  pool_name                        = var.teamcenter_fsc.primary_pool
  subnet_id                        = var.teamcenter_fsc.subnet_id
  zone                             = var.teamcenter_fsc.primary_zone
  service_level                    = "Premium"
  storage_quota_in_gb              = var.teamcenter_fsc.quota_gib
  protocols                        = ["CIFS"]
  network_features                 = "Standard"
  security_style                   = "ntfs"
  smb3_protocol_encryption_enabled = true
  tags                             = local.tags
}

resource "azurerm_netapp_volume" "fsc_replica" {
  count                            = var.teamcenter_fsc == null ? 0 : 1
  name                             = "${var.teamcenter_fsc.prefix}-replica"
  volume_path                      = "${var.teamcenter_fsc.prefix}-replica"
  location                         = var.teamcenter_fsc.location
  resource_group_name              = var.teamcenter_fsc.resource_group
  account_name                     = var.teamcenter_fsc.account
  pool_name                        = var.teamcenter_fsc.replica_pool
  subnet_id                        = var.teamcenter_fsc.subnet_id
  zone                             = var.teamcenter_fsc.replica_zone
  service_level                    = "Premium"
  storage_quota_in_gb              = var.teamcenter_fsc.quota_gib
  protocols                        = ["CIFS"]
  network_features                 = "Standard"
  security_style                   = "ntfs"
  smb3_protocol_encryption_enabled = true
  tags                             = local.tags

  data_protection_replication {
    endpoint_type             = "dst"
    remote_volume_location    = azurerm_netapp_volume.fsc_primary[0].location
    remote_volume_resource_id = azurerm_netapp_volume.fsc_primary[0].id
    replication_frequency     = "10minutes"
  }
}

output "teamcenter_fsc_volume_ids" {
  value = var.teamcenter_fsc == null ? {} : {
    primary = azurerm_netapp_volume.fsc_primary[0].id
    replica = azurerm_netapp_volume.fsc_replica[0].id
  }
}
