variable "oracle_layout" {
  description = "Optional Oracle NFSv3 application volume group. Set the zone of the existing Oracle VM, its private IPv4 address and measured capacity and throughput."
  type = object({
    sid            = string
    zone           = string
    db_host_ipv4   = string
    bootstrap_root = optional(bool, false)
    pool_size_tib  = number
    volumes = object({
      ora-data1      = object({ gib = number, mibps = number })
      ora-log        = object({ gib = number, mibps = number })
      ora-log-mirror = object({ gib = number, mibps = number })
      ora-backup     = object({ gib = number, mibps = number })
    })
  })
  default = null
  validation {
    condition = var.oracle_layout == null ? true : try(
      can(regex("^[A-Za-z][A-Za-z0-9]{2,7}$", var.oracle_layout.sid)) &&
      contains(["1", "2", "3"], var.oracle_layout.zone) &&
      can(cidrnetmask("${var.oracle_layout.db_host_ipv4}/32")) &&
      var.oracle_layout.pool_size_tib >= 4 && floor(var.oracle_layout.pool_size_tib) == var.oracle_layout.pool_size_tib &&
      alltrue([for v in values(var.oracle_layout.volumes) : v.gib >= 50 && v.gib <= 102400 && floor(v.gib) == v.gib && v.mibps > 0 && floor(v.mibps) == v.mibps]) &&
      sum([for v in values(var.oracle_layout.volumes) : v.gib]) <= var.oracle_layout.pool_size_tib * 1024 &&
      sum([for v in values(var.oracle_layout.volumes) : v.mibps]) <= var.oracle_layout.pool_size_tib * 64,
      false
    )
    error_message = "Use an Oracle SID (3–8 alphanumerics beginning with a letter), the database VM's zone and IPv4 address, and volume quotas and throughput within the Premium manual pool capacity."
  }
}

resource "azurerm_netapp_pool" "oracle" {
  count               = var.oracle_layout == null ? 0 : 1
  name                = "oracle-${lower(var.oracle_layout.sid)}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_netapp_account.main.name
  service_level       = "Premium"
  qos_type            = "Manual"
  size_in_tb          = var.oracle_layout.pool_size_tib
  tags                = local.tags
}

resource "azurerm_netapp_volume_group_oracle" "database" {
  count                  = var.oracle_layout == null ? 0 : 1
  name                   = "oracle-${lower(var.oracle_layout.sid)}"
  location               = azurerm_resource_group.main.location
  resource_group_name    = azurerm_resource_group.main.name
  account_name           = azurerm_netapp_account.main.name
  application_identifier = upper(var.oracle_layout.sid)
  group_description      = "Oracle data, redo, mirrored redo and recovery"

  dynamic "volume" {
    for_each = ["ora-data1", "ora-log", "ora-log-mirror", "ora-backup"]
    content {
      name                       = "${lower(var.oracle_layout.sid)}-${volume.value}"
      volume_path                = "${lower(var.oracle_layout.sid)}-${volume.value}"
      capacity_pool_id           = azurerm_netapp_pool.oracle[0].id
      subnet_id                  = azurerm_subnet.netapp.id
      service_level              = "Premium"
      zone                       = var.oracle_layout.zone
      volume_spec_name           = volume.value
      storage_quota_in_gb        = var.oracle_layout.volumes[volume.value].gib
      throughput_in_mibps        = var.oracle_layout.volumes[volume.value].mibps
      protocols                  = ["NFSv3"]
      security_style             = "unix"
      snapshot_directory_visible = false
      tags                       = local.tags

      export_policy_rule {
        rule_index          = 1
        allowed_clients     = "${var.oracle_layout.db_host_ipv4}/32"
        nfsv3_enabled       = true
        nfsv41_enabled      = false
        unix_read_only      = false
        unix_read_write     = true
        root_access_enabled = var.oracle_layout.bootstrap_root
      }
    }
  }
}

output "oracle_volume_ids" {
  value = var.oracle_layout == null ? {} : {
    for v in azurerm_netapp_volume_group_oracle.database[0].volume : v.volume_spec_name => v.id
  }
}
