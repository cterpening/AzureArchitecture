variable "sql_server_layout" {
  description = "Optional SQL Server data and log SMB shares in an existing regional Premium pool on an AD-connected NetApp account."
  type = object({
    resource_group = string
    account        = string
    pool           = string
    location       = string
    zone           = string
    subnet_id      = string
    prefix         = string
    data_gib       = number
    log_gib        = number
  })
  default = null
  validation {
    condition = var.sql_server_layout == null ? true : try(
      can(regex("^[a-z][a-z0-9-]{1,35}$", var.sql_server_layout.prefix)) &&
      contains(["1", "2", "3"], var.sql_server_layout.zone) &&
      alltrue([for n in [var.sql_server_layout.data_gib, var.sql_server_layout.log_gib] :
        n >= 50 && n <= 102400 && n == floor(n)
      ]),
      false
    )
    error_message = "Supply a 2–36 character lowercase share prefix, SQL VM zone and whole volume sizes from 50 to 102400 GiB."
  }
}

resource "azurerm_netapp_volume" "sql_server" {
  for_each = var.sql_server_layout == null ? {} : {
    data = var.sql_server_layout.data_gib
    log  = var.sql_server_layout.log_gib
  }
  name                                = "${var.sql_server_layout.prefix}-${each.key}"
  volume_path                         = "${var.sql_server_layout.prefix}-${each.key}"
  resource_group_name                 = var.sql_server_layout.resource_group
  account_name                        = var.sql_server_layout.account
  pool_name                           = var.sql_server_layout.pool
  location                            = var.sql_server_layout.location
  zone                                = var.sql_server_layout.zone
  subnet_id                           = var.sql_server_layout.subnet_id
  service_level                       = "Premium"
  network_features                    = "Standard"
  protocols                           = ["CIFS"]
  security_style                      = "ntfs"
  smb_continuous_availability_enabled = true
  storage_quota_in_gb                 = each.value
  tags                                = local.tags
}

output "sql_server_volumes" {
  description = "Use the ANF mount targets to build the NTFS data and log UNC paths on the SQL Server VM."
  value = { for key, v in azurerm_netapp_volume.sql_server : key => {
    id           = v.id
    share        = v.volume_path
    server_fqdns = distinct(v.mount_target[*].smb_server_fqdn)
  } }
}
