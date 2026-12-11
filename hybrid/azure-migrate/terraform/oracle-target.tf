variable "oracle_target" {
  description = "Optional private Oracle Linux physical-standby host built from an approved gallery image."
  type = object({
    name             = string, imageId = string, sshPublicKey = string, vmSize = string, zone = string
    hubResourceGroup = string, hubVnet = string, hubApplianceIp = string
    targetVnetCidr   = string, targetSubnetCidr = string, targetAddress = string
    sourceCidr       = string, managementCidr = string, listenerPort = number
    dataDiskGiB      = number, recoveryDiskGiB = number
  })
  default = null
  validation {
    condition = var.oracle_target == null ? true : (
      can(regex("^[a-z][a-z0-9-]{2,20}$", var.oracle_target.name)) &&
      can(regex("(?i)/providers/Microsoft.Compute/galleries/[^/]+/images/[^/]+/versions/[^/]+$", var.oracle_target.imageId)) &&
      !endswith(lower(var.oracle_target.imageId), "/latest") && var.oracle_target.dataDiskGiB > 0 && var.oracle_target.recoveryDiskGiB > 0 &&
      var.oracle_target.listenerPort >= 1 && var.oracle_target.listenerPort <= 65535
    )
    error_message = "Supply a lowercase target name, an explicit gallery image version, positive disk sizes and a TCP listener port."
  }
}

locals {
  oracle = var.oracle_target == null ? {} : { target = var.oracle_target }
}

data "azurerm_virtual_network" "oracle_hub" {
  for_each            = local.oracle
  name                = each.value.hubVnet
  resource_group_name = each.value.hubResourceGroup
}

resource "azurerm_virtual_network" "oracle" {
  for_each            = local.oracle
  name                = "vnet-${each.value.name}"
  resource_group_name = azurerm_resource_group.this.name
  location            = var.location
  address_space       = [each.value.targetVnetCidr]
  tags                = local.tags
}

resource "azurerm_subnet" "oracle" {
  for_each             = local.oracle
  name                 = "database"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.oracle[each.key].name
  address_prefixes     = [each.value.targetSubnetCidr]
}

resource "azurerm_virtual_network_peering" "oracle_to_hub" {
  for_each                  = local.oracle
  name                      = "to-migration-hub"
  resource_group_name       = azurerm_resource_group.this.name
  virtual_network_name      = azurerm_virtual_network.oracle[each.key].name
  remote_virtual_network_id = data.azurerm_virtual_network.oracle_hub[each.key].id
  allow_forwarded_traffic   = true
}

resource "azurerm_virtual_network_peering" "hub_to_oracle" {
  for_each                  = local.oracle
  name                      = "to-${each.value.name}"
  resource_group_name       = each.value.hubResourceGroup
  virtual_network_name      = each.value.hubVnet
  remote_virtual_network_id = azurerm_virtual_network.oracle[each.key].id
  allow_forwarded_traffic   = true
  depends_on                = [azurerm_virtual_network_peering.oracle_to_hub]
}

resource "azurerm_route_table" "oracle" {
  for_each            = local.oracle
  name                = "rt-${each.value.name}"
  resource_group_name = azurerm_resource_group.this.name
  location            = var.location
  tags                = local.tags
  route {
    name                   = "source-database"
    address_prefix         = each.value.sourceCidr
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = each.value.hubApplianceIp
  }
}

resource "azurerm_subnet_route_table_association" "oracle" {
  for_each       = local.oracle
  subnet_id      = azurerm_subnet.oracle[each.key].id
  route_table_id = azurerm_route_table.oracle[each.key].id
}

resource "azurerm_network_security_group" "oracle" {
  for_each            = local.oracle
  name                = "nsg-${each.value.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags
  dynamic "security_rule" {
    for_each = {
      listener = { priority = 100, source = each.value.sourceCidr, port = tostring(each.value.listenerPort), access = "Allow", protocol = "Tcp" }
      admin    = { priority = 110, source = each.value.managementCidr, port = "22", access = "Allow", protocol = "Tcp" }
      deny     = { priority = 4096, source = "*", port = "*", access = "Deny", protocol = "*" }
    }
    content {
      name                       = security_rule.key
      direction                  = "Inbound"
      source_port_range          = "*"
      destination_address_prefix = "*"
      priority                   = security_rule.value.priority
      source_address_prefix      = security_rule.value.source
      destination_port_range     = security_rule.value.port
      protocol                   = security_rule.value.protocol
      access                     = security_rule.value.access
    }
  }
}

resource "azurerm_subnet_network_security_group_association" "oracle" {
  for_each                  = local.oracle
  subnet_id                 = azurerm_subnet.oracle[each.key].id
  network_security_group_id = azurerm_network_security_group.oracle[each.key].id
}

resource "azurerm_network_interface" "oracle" {
  for_each            = local.oracle
  name                = "nic-${each.value.name}"
  resource_group_name = azurerm_resource_group.this.name
  location            = var.location
  tags                = local.tags
  ip_configuration {
    name                          = "database"
    subnet_id                     = azurerm_subnet.oracle[each.key].id
    private_ip_address_allocation = "Static"
    private_ip_address            = each.value.targetAddress
  }
}

resource "azurerm_linux_virtual_machine" "oracle" {
  for_each                        = local.oracle
  name                            = each.value.name
  resource_group_name             = azurerm_resource_group.this.name
  location                        = var.location
  size                            = each.value.vmSize
  zone                            = each.value.zone
  admin_username                  = "migrationops"
  disable_password_authentication = true
  source_image_id                 = each.value.imageId
  network_interface_ids           = [azurerm_network_interface.oracle[each.key].id]
  tags                            = local.tags
  identity { type = "SystemAssigned" }
  admin_ssh_key {
    username   = "migrationops"
    public_key = each.value.sshPublicKey
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  boot_diagnostics {}
  depends_on = [azurerm_subnet_network_security_group_association.oracle, azurerm_subnet_route_table_association.oracle]
}

locals {
  oracle_disks = var.oracle_target == null ? {} : {
    data     = { size = var.oracle_target.dataDiskGiB, lun = 0 }
    recovery = { size = var.oracle_target.recoveryDiskGiB, lun = 1 }
  }
}

resource "azurerm_managed_disk" "oracle" {
  for_each             = local.oracle_disks
  name                 = "disk-${var.oracle_target.name}-${each.key}"
  resource_group_name  = azurerm_resource_group.this.name
  location             = var.location
  zone                 = var.oracle_target.zone
  storage_account_type = "Premium_LRS"
  create_option        = "Empty"
  disk_size_gb         = each.value.size
  tags                 = local.tags
}

resource "azurerm_virtual_machine_data_disk_attachment" "oracle" {
  for_each           = local.oracle_disks
  managed_disk_id    = azurerm_managed_disk.oracle[each.key].id
  virtual_machine_id = azurerm_linux_virtual_machine.oracle["target"].id
  lun                = each.value.lun
  caching            = "None"
}
