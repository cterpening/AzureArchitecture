terraform {
  required_version = ">= 1.13.5, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 5.16.0"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.9.1"
    }
    time = {
      source  = "hashicorp/time"
      version = "= 0.14.2"
    }
  }
}
provider "azurerm" {
  resource_provider_registrations = "none"
  features {}
}
locals {
  tags = merge({
    Environment        = "Sandbox"
    Workload           = var.prefix
    ManagedBy          = "Terraform"
    Owner              = "Platform"
    CostCenter         = "Sandbox"
    DataClassification = "Internal"
  }, var.tags)
  block          = cidrsubnet("10.0.0.0/8", 6, var.network_slot)
  shared         = cidrsubnet(local.block, 2, 1)
  app            = cidrsubnet(local.block, 2, 2)
  bastion_subnet = cidrsubnet(local.shared, 10, 0)
  app_subnet     = cidrsubnet(local.app, 8, 1)
}
resource "azurerm_resource_group" "sandbox" {
  name     = "rg-${var.prefix}"
  location = var.location
  tags     = local.tags
}
resource "azurerm_virtual_network" "shared" {
  name                = "vnet-${var.prefix}-shared"
  resource_group_name = azurerm_resource_group.sandbox.name
  location            = var.location
  address_space       = [local.shared]
  tags                = local.tags
}
resource "azurerm_subnet" "bastion" {
  name                 = "AzureBastionSubnet"
  resource_group_name  = azurerm_resource_group.sandbox.name
  virtual_network_name = azurerm_virtual_network.shared.name
  address_prefixes     = [local.bastion_subnet]
}

resource "azurerm_virtual_network" "app" {
  count               = var.modules.application_network ? 1 : 0
  name                = "vnet-${var.prefix}-app"
  resource_group_name = azurerm_resource_group.sandbox.name
  location            = var.location
  address_space       = [local.app]
  tags                = local.tags
}
resource "azurerm_subnet" "workload" {
  count                           = var.modules.application_network ? 1 : 0
  name                            = "snet-app"
  resource_group_name             = azurerm_resource_group.sandbox.name
  virtual_network_name            = azurerm_virtual_network.app[0].name
  address_prefixes                = [local.app_subnet]
  default_outbound_access_enabled = false
}
resource "azurerm_virtual_network_peering" "shared_to_app" {
  count                        = var.modules.application_network ? 1 : 0
  name                         = "shared-to-app"
  resource_group_name          = azurerm_resource_group.sandbox.name
  virtual_network_name         = azurerm_virtual_network.shared.name
  remote_virtual_network_id    = azurerm_virtual_network.app[0].id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  allow_gateway_transit        = false
  use_remote_gateways          = false
}
resource "azurerm_virtual_network_peering" "app_to_shared" {
  count                        = var.modules.application_network ? 1 : 0
  name                         = "app-to-shared"
  resource_group_name          = azurerm_resource_group.sandbox.name
  virtual_network_name         = azurerm_virtual_network.app[0].name
  remote_virtual_network_id    = azurerm_virtual_network.shared.id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  allow_gateway_transit        = false
  use_remote_gateways          = false
  depends_on                   = [azurerm_virtual_network_peering.shared_to_app]
}
resource "azurerm_network_security_group" "app" {
  count               = var.modules.application_network ? 1 : 0
  name                = "nsg-${var.prefix}-app"
  resource_group_name = azurerm_resource_group.sandbox.name
  location            = var.location
  tags                = local.tags
  dynamic "security_rule" {
    for_each = var.modules.bastion ? [1] : []
    content {
      name                       = "bastion-ssh"
      priority                   = 100
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "22"
      source_address_prefix      = local.bastion_subnet
      destination_address_prefix = local.app_subnet
    }
  }
  security_rule {
    name                       = "deny-other-inbound"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}
resource "azurerm_subnet_network_security_group_association" "app" {
  count                     = var.modules.application_network ? 1 : 0
  subnet_id                 = azurerm_subnet.workload[0].id
  network_security_group_id = azurerm_network_security_group.app[0].id
}

resource "azurerm_public_ip" "bastion" {
  count               = var.modules.bastion ? 1 : 0
  name                = "pip-${var.prefix}-bastion"
  resource_group_name = azurerm_resource_group.sandbox.name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}
resource "azurerm_bastion_host" "shared" {
  count               = var.modules.bastion ? 1 : 0
  name                = "bas-${var.prefix}"
  resource_group_name = azurerm_resource_group.sandbox.name
  location            = var.location
  sku                 = "Standard"
  tunneling_enabled   = true
  ip_configuration {
    name                 = "management"
    subnet_id            = azurerm_subnet.bastion.id
    public_ip_address_id = azurerm_public_ip.bastion[0].id
  }
  tags = local.tags
}
resource "azurerm_network_interface" "linux" {
  count               = var.modules.linux_jumpbox ? 1 : 0
  name                = "nic-${var.prefix}-linux"
  resource_group_name = azurerm_resource_group.sandbox.name
  location            = var.location
  tags                = local.tags
  ip_configuration {
    name                          = "private"
    subnet_id                     = azurerm_subnet.workload[0].id
    private_ip_address_allocation = "Dynamic"
  }
  depends_on = [azurerm_subnet_network_security_group_association.app]
}
resource "azurerm_linux_virtual_machine" "jump" {
  count                           = var.modules.linux_jumpbox ? 1 : 0
  name                            = "vm-${var.prefix}-linux"
  resource_group_name             = azurerm_resource_group.sandbox.name
  location                        = var.location
  size                            = "Standard_D2s_v5"
  admin_username                  = var.linux_admin_username
  disable_password_authentication = true
  secure_boot_enabled             = true
  vtpm_enabled                    = true
  tags                            = local.tags
  network_interface_ids           = [azurerm_network_interface.linux[0].id]
  identity { type = "SystemAssigned" }
  admin_ssh_key {
    username   = var.linux_admin_username
    public_key = trimspace(var.modules.ssh_public_key)
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }
  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
  boot_diagnostics {}
}

locals {
  reader_scopes = var.modules.operator_group_id == "" ? {} : {
    vm          = azurerm_linux_virtual_machine.jump[0].id
    nic         = azurerm_network_interface.linux[0].id
    app_network = azurerm_virtual_network.app[0].id
    bastion     = azurerm_bastion_host.shared[0].id
  }
}
resource "azurerm_role_assignment" "operator" {
  for_each             = local.reader_scopes
  scope                = each.value
  principal_id         = var.modules.operator_group_id
  principal_type       = "Group"
  role_definition_name = "Reader"
}

resource "azurerm_log_analytics_workspace" "sandbox" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "law-${var.prefix}"
  resource_group_name = azurerm_resource_group.sandbox.name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "shared" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "sandbox-network"
  target_resource_id         = azurerm_virtual_network.shared.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.sandbox[0].id
  enabled_log { category = "VMProtectionAlerts" }
}
resource "azurerm_monitor_diagnostic_setting" "bastion" {
  count                      = var.enable_monitoring && var.modules.bastion ? 1 : 0
  name                       = "sandbox-access"
  target_resource_id         = azurerm_bastion_host.shared[0].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.sandbox[0].id
  enabled_log { category = "BastionAuditLogs" }
}
output "shared_network_id" { value = azurerm_virtual_network.shared.id }
output "linux_vm_id" { value = try(azurerm_linux_virtual_machine.jump[0].id, null) }
output "bastion_name" { value = try(azurerm_bastion_host.shared[0].name, null) }
