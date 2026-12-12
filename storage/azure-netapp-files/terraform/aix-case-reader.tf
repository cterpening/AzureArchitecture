variable "aix_case_reader" {
  description = "Optional private RHEL case-document VM and dedicated NFS archive. Reserve two distinct host IPv4 addresses and a region-available RHEL 9 image version."
  type = object({
    app_subnet_id           = string, reader_ipv4 = string, importer_ipv4 = string, ssh_public_key = string, image_version = string
    bootstrap_importer_root = optional(bool, false)
  })
  default = null
  validation {
    condition = var.aix_case_reader == null ? true : try(
      alltrue([for ip in [var.aix_case_reader.reader_ipv4, var.aix_case_reader.importer_ipv4] :
        cidrhost("${ip}/32", 0) == ip && length(regexall(":", ip)) == 0
      ]) && var.aix_case_reader.reader_ipv4 != var.aix_case_reader.importer_ipv4 &&
      can(regex("^9\\.[0-9]+\\.[0-9]+$", var.aix_case_reader.image_version)),
      false
    )
    error_message = "Supply distinct IPv4 hosts and an exact RHEL 9 image version."
  }
}

resource "azurerm_netapp_volume" "documents" {
  count               = var.aix_case_reader == null ? 0 : 1
  name                = "case-documents"
  volume_path         = "case-documents"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  account_name        = azurerm_netapp_pool.main.account_name
  pool_name           = azurerm_netapp_pool.main.name
  subnet_id           = azurerm_subnet.netapp.id
  service_level       = var.service_level
  storage_quota_in_gb = var.volume_size_gb
  protocols           = ["NFSv3"]
  security_style      = "unix"
  tags                = local.tags

  export_policy_rule {
    rule_index          = 1
    allowed_clients     = ["${var.aix_case_reader.importer_ipv4}/32"]
    protocol            = ["NFSv3"]
    unix_read_write     = true
    unix_read_only      = false
    root_access_enabled = var.aix_case_reader.bootstrap_importer_root
  }
  export_policy_rule {
    rule_index          = 2
    allowed_clients     = ["${var.aix_case_reader.reader_ipv4}/32"]
    protocol            = ["NFSv3"]
    unix_read_only      = true
    unix_read_write     = false
    root_access_enabled = false
  }
}

resource "azurerm_network_interface" "reader" {
  count               = var.aix_case_reader == null ? 0 : 1
  name                = "nic-case-reader"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
  ip_configuration {
    name                          = "private"
    subnet_id                     = var.aix_case_reader.app_subnet_id
    private_ip_address_allocation = "Static"
    private_ip_address            = var.aix_case_reader.reader_ipv4
  }
}

resource "azurerm_linux_virtual_machine" "reader" {
  count                           = var.aix_case_reader == null ? 0 : 1
  name                            = "case-reader"
  location                        = azurerm_resource_group.main.location
  resource_group_name             = azurerm_resource_group.main.name
  size                            = "Standard_D2s_v5"
  network_interface_ids           = [azurerm_network_interface.reader[0].id]
  admin_username                  = "caseadmin"
  disable_password_authentication = true
  secure_boot_enabled             = true
  vtpm_enabled                    = true
  tags                            = local.tags
  source_image_reference {
    publisher = "RedHat"
    offer     = "RHEL"
    sku       = "9-lvm-gen2"
    version   = var.aix_case_reader.image_version
  }
  admin_ssh_key {
    username   = "caseadmin"
    public_key = var.aix_case_reader.ssh_public_key
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  identity { type = "SystemAssigned" }
  boot_diagnostics {}
}

output "aix_reader_principal_id" {
  description = "Grant this system identity SELECT on the case-document table in the private Azure SQL database."
  value       = var.aix_case_reader == null ? null : azurerm_linux_virtual_machine.reader[0].identity[0].principal_id
}
