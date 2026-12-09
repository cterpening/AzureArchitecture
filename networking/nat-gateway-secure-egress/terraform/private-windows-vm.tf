variable "enable_windows_vm" {
  description = "Add one private Windows Server VM to the existing workload subnet."
  type        = bool
  default     = false
}
variable "windows_admin_password" {
  description = "Windows local administrator credential. Supply externally when enabling the VM."
  type        = string
  sensitive   = true
  default     = null
  validation {
    condition     = var.windows_admin_password == null ? true : (length(var.windows_admin_password) >= 12 && length(var.windows_admin_password) <= 123)
    error_message = "Supply a Windows administrator password of 12 to 123 characters."
  }
}
variable "windows_admin_username" {
  description = "Local Windows administrator login."
  type        = string
  default     = "vmoperator"
}
variable "windows_image_version" {
  description = "Windows Server 2025 Azure Edition marketplace image version. Pin an available version for a controlled release."
  type        = string
  default     = "latest"
}
locals {
  windows_vm_name = "vm-${var.project_name}-${var.environment}-${local.resource_suffix}"
}
resource "azurerm_network_security_group" "windows" {
  count               = var.enable_windows_vm ? 1 : 0
  name                = "nsg-${local.windows_vm_name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
  security_rule {
    name                       = "AllowBastionRdp"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "3389"
    source_address_prefix      = var.bastion_subnet_prefix
    destination_address_prefix = "*"
  }
  security_rule {
    name                       = "DenyOtherInbound"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}
resource "azurerm_network_interface" "windows" {
  count               = var.enable_windows_vm ? 1 : 0
  name                = "nic-${local.windows_vm_name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
  ip_configuration {
    name                          = "private"
    subnet_id                     = azurerm_subnet.workload.id
    private_ip_address_allocation = "Dynamic"
  }
}
resource "azurerm_network_interface_security_group_association" "windows" {
  count                     = var.enable_windows_vm ? 1 : 0
  network_interface_id      = azurerm_network_interface.windows[0].id
  network_security_group_id = azurerm_network_security_group.windows[0].id
}
resource "azurerm_windows_virtual_machine" "private" {
  count                 = var.enable_windows_vm ? 1 : 0
  name                  = local.windows_vm_name
  computer_name         = "win${substr(md5(local.windows_vm_name), 0, 12)}"
  resource_group_name   = azurerm_resource_group.main.name
  location              = azurerm_resource_group.main.location
  size                  = "Standard_D2s_v5"
  zone                  = "1"
  admin_username        = var.windows_admin_username
  admin_password        = var.windows_admin_password
  network_interface_ids = [azurerm_network_interface.windows[0].id]
  secure_boot_enabled   = true
  vtpm_enabled          = true
  patch_mode            = "AutomaticByPlatform"
  patch_assessment_mode = "AutomaticByPlatform"
  identity { type = "SystemAssigned" }
  boot_diagnostics {}
  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2025-datacenter-azure-edition"
    version   = var.windows_image_version
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  tags       = local.common_tags
  depends_on = [azurerm_network_interface_security_group_association.windows, azurerm_subnet_nat_gateway_association.workload]
  lifecycle {
    precondition {
      condition     = var.windows_admin_password != null
      error_message = "Enabling the Windows VM requires an administrator password."
    }
  }
}
resource "azurerm_managed_disk" "windows_data" {
  count                = var.enable_windows_vm ? 1 : 0
  name                 = "disk-${local.windows_vm_name}-data"
  resource_group_name  = azurerm_resource_group.main.name
  location             = azurerm_resource_group.main.location
  zone                 = "1"
  create_option        = "Empty"
  disk_size_gb         = 32
  storage_account_type = "Premium_LRS"
  tags                 = local.common_tags
}
resource "azurerm_virtual_machine_data_disk_attachment" "windows" {
  count              = var.enable_windows_vm ? 1 : 0
  managed_disk_id    = azurerm_managed_disk.windows_data[0].id
  virtual_machine_id = azurerm_windows_virtual_machine.private[0].id
  lun                = 0
  caching            = "ReadOnly"
}
output "windows_vm_name" { value = try(azurerm_windows_virtual_machine.private[0].name, null) }
