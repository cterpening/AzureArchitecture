# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_public_ip_prefix" "nat" {
  name                = "pip-prefix-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  prefix_length       = var.public_ip_prefix_length
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.common_tags
}

resource "azurerm_public_ip" "nat" {
  name                = "pip-nat-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.common_tags
}

resource "azurerm_nat_gateway" "main" {
  name                    = "ng-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name     = azurerm_resource_group.main.name
  location                = azurerm_resource_group.main.location
  sku_name                = "Standard"
  idle_timeout_in_minutes = var.idle_timeout_minutes
  zones                   = ["1"]
  tags                    = local.common_tags
}

resource "azurerm_nat_gateway_public_ip_association" "main" {
  nat_gateway_id       = azurerm_nat_gateway.main.id
  public_ip_address_id = azurerm_public_ip.nat.id
}

resource "azurerm_nat_gateway_public_ip_prefix_association" "main" {
  nat_gateway_id      = azurerm_nat_gateway.main.id
  public_ip_prefix_id = azurerm_public_ip_prefix.nat.id
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.vnet_address_space]
  tags                = local.common_tags
}

resource "azurerm_subnet" "workload" {
  name                              = "snet-workload"
  resource_group_name               = azurerm_resource_group.main.name
  virtual_network_name              = azurerm_virtual_network.main.name
  address_prefixes                  = [var.workload_subnet_prefix]
  private_endpoint_network_policies = "Enabled"
}

resource "azurerm_subnet_nat_gateway_association" "workload" {
  subnet_id      = azurerm_subnet.workload.id
  nat_gateway_id = azurerm_nat_gateway.main.id
}

resource "azurerm_subnet" "bastion" {
  name                              = "AzureBastionSubnet"
  resource_group_name               = azurerm_resource_group.main.name
  virtual_network_name              = azurerm_virtual_network.main.name
  address_prefixes                  = [var.bastion_subnet_prefix]
  private_endpoint_network_policies = "Enabled"
}

resource "azurerm_network_security_group" "workload" {
  name                = "nsg-workload-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  security_rule {
    name                       = "DenyInternetInbound"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowVnetInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "VirtualNetwork"
  }
}

resource "azurerm_subnet_network_security_group_association" "workload" {
  subnet_id                 = azurerm_subnet.workload.id
  network_security_group_id = azurerm_network_security_group.workload.id
}

resource "azurerm_public_ip" "bastion" {
  name                = "pip-bastion-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.common_tags
}

resource "azurerm_bastion_host" "main" {
  name                = "bas-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  ip_configuration {
    name                 = "configuration"
    subnet_id            = azurerm_subnet.bastion.id
    public_ip_address_id = azurerm_public_ip.bastion.id
  }
}

# The regional watcher can be shared by every workload in the subscription.
removed {
  from = azurerm_network_watcher.main
  lifecycle {
    destroy = false
  }
}

data "azurerm_network_watcher" "legacy" {
  count               = var.enable_legacy_nsg_flow_log ? 1 : 0
  name                = var.legacy_network_watcher == null ? "nw-${var.project_name}-${var.environment}-${local.resource_suffix}" : var.legacy_network_watcher.name
  resource_group_name = var.legacy_network_watcher == null ? azurerm_resource_group.main.name : var.legacy_network_watcher.resource_group_name
}

resource "azurerm_storage_account" "flow_logs" {
  name                             = local.flow_storage_name
  resource_group_name              = azurerm_resource_group.main.name
  location                         = azurerm_resource_group.main.location
  account_tier                     = "Standard"
  account_replication_type         = "LRS"
  min_tls_version                  = "TLS1_2"
  allow_nested_items_to_be_public  = true
  cross_tenant_replication_enabled = true
  tags                             = local.common_tags
}

resource "azurerm_network_watcher_flow_log" "workload" {
  count = var.enable_legacy_nsg_flow_log ? 1 : 0

  network_watcher_name = data.azurerm_network_watcher.legacy[0].name
  resource_group_name  = data.azurerm_network_watcher.legacy[0].resource_group_name
  name                 = "fl-workload-${local.resource_suffix}"

  target_resource_id = azurerm_network_security_group.workload.id
  storage_account_id = azurerm_storage_account.flow_logs.id
  enabled            = true
  version            = 2

  retention_policy {
    enabled = true
    days    = var.flow_log_retention_days
  }

  dynamic "traffic_analytics" {
    for_each = var.enable_monitoring ? [1] : []
    content {
      enabled               = true
      workspace_id          = azurerm_log_analytics_workspace.main[0].workspace_id
      workspace_region      = azurerm_log_analytics_workspace.main[0].location
      workspace_resource_id = azurerm_log_analytics_workspace.main[0].id
      interval_in_minutes   = 10
    }
  }
}
moved {
  from = azurerm_network_watcher_flow_log.workload
  to   = azurerm_network_watcher_flow_log.workload[0]
}
