resource "azurerm_public_ip" "egress" {
  count               = var.modules.linux_workload ? 1 : 0
  name                = "pip-${var.prefix}-egress"
  resource_group_name = azurerm_resource_group.sandbox.name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

module "nat_workload" {
  source  = "Azure/avm-res-network-natgateway/azurerm"
  version = "0.4.0"
  count   = var.modules.linux_workload ? 1 : 0

  name                    = "nat-${var.prefix}"
  tags                    = local.tags
  enable_telemetry        = var.enable_avm_telemetry
  parent_id               = azurerm_resource_group.sandbox.id
  location                = var.location
  idle_timeout_in_minutes = 4
  sku_name                = "Standard"
  zones                   = []
  public_ip_resource_ids  = [azurerm_public_ip.egress[0].id]
}



resource "azurerm_subnet_nat_gateway_association" "workload" {
  count          = var.modules.linux_workload ? 1 : 0
  subnet_id      = azurerm_subnet.workload[0].id
  nat_gateway_id = module.nat_workload[0].resource_id
}

resource "azurerm_managed_disk" "data" {
  count                = var.modules.linux_workload ? 1 : 0
  name                 = "disk-${var.prefix}-data"
  resource_group_name  = azurerm_resource_group.sandbox.name
  location             = var.location
  storage_account_type = "Premium_LRS"
  create_option        = "Empty"
  disk_size_gb         = 32
  tags                 = local.tags
}

resource "azurerm_virtual_machine_data_disk_attachment" "data" {
  count              = var.modules.linux_workload ? 1 : 0
  managed_disk_id    = azurerm_managed_disk.data[0].id
  virtual_machine_id = azurerm_linux_virtual_machine.jump[0].id
  lun                = 0
  caching            = "ReadOnly"
}
