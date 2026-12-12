terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

variable "name" {
  type    = string
  default = "private-origin"
}
variable "location" {
  type    = string
  default = "eastus2"
}
variable "admin_group_id" {
  type = string
  validation {
    condition     = can(regex("(?i)^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$", var.admin_group_id))
    error_message = "Supply the platform administrators Microsoft Entra group object ID."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags = merge({
    Environment        = "dev"
    Workload           = "aks-front-door-origin"
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
  }, var.tags)
  subnets = { system = "10.77.4.0/24", apps = "10.77.8.0/22", ingress = "10.77.2.0/24", privatelink = "10.77.3.0/24" }
}
data "azurerm_client_config" "main" {}
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.name}-aks"
  location = var.location
  tags     = local.tags
}
resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.77.0.0/16"]
  tags                = local.tags
}
resource "azurerm_subnet" "main" {
  for_each                                      = local.subnets
  name                                          = each.key
  resource_group_name                           = azurerm_resource_group.main.name
  virtual_network_name                          = azurerm_virtual_network.main.name
  address_prefixes                              = [each.value]
  private_link_service_network_policies_enabled = each.key != "privatelink"
}
resource "azurerm_subnet" "api" {
  name                 = "api-server"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.77.1.0/27"]
  delegation {
    name = "apiserver"
    service_delegation {
      name    = "Microsoft.ContainerService/managedClusters"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}
resource "azurerm_public_ip" "egress" {
  name                = "egress-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway" "nodes" {
  name                = "nat-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway_public_ip_association" "nodes" {
  nat_gateway_id       = azurerm_nat_gateway.nodes.id
  public_ip_address_id = azurerm_public_ip.egress.id
}
resource "azurerm_subnet_nat_gateway_association" "nodes" {
  for_each       = toset(["system", "apps"])
  subnet_id      = azurerm_subnet.main[each.key].id
  nat_gateway_id = azurerm_nat_gateway.nodes.id
}
resource "azurerm_user_assigned_identity" "cluster" {
  name                = "id-${var.name}-cluster"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}
resource "azurerm_role_assignment" "network" {
  scope                = azurerm_virtual_network.main.id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_user_assigned_identity.cluster.principal_id
  principal_type       = "ServicePrincipal"
}
resource "azurerm_kubernetes_cluster" "main" {
  name                                = "aks-${var.name}"
  location                            = var.location
  resource_group_name                 = azurerm_resource_group.main.name
  node_resource_group                 = "rg-${var.name}-nodes"
  dns_prefix                          = var.name
  private_cluster_enabled             = true
  private_cluster_public_fqdn_enabled = false
  local_account_disabled              = true
  role_based_access_control_enabled   = true
  azure_active_directory_role_based_access_control {
    admin_group_object_ids = [var.admin_group_id]
    azure_rbac_enabled     = false
  }
  api_server_access_profile {
    virtual_network_integration_enabled = true
    subnet_id                           = azurerm_subnet.api.id
  }
  node_provisioning_profile {
    mode               = "Manual"
    default_node_pools = "None"
  }
  default_node_pool {
    name                         = "system"
    vm_size                      = "Standard_D4s_v5"
    node_count                   = 2
    only_critical_addons_enabled = true
    vnet_subnet_id               = azurerm_subnet.main["system"].id
  }
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.cluster.id]
  }
  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_policy      = "calico"
    outbound_type       = "userAssignedNATGateway"
    pod_cidr            = "10.80.0.0/16"
    service_cidr        = "10.82.0.0/16"
    dns_service_ip      = "10.82.0.10"
  }
  tags       = local.tags
  depends_on = [azurerm_role_assignment.network, azurerm_nat_gateway_public_ip_association.nodes, azurerm_subnet_nat_gateway_association.nodes]
}
resource "azurerm_kubernetes_cluster_node_pool" "apps" {
  name                  = "apps"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = "Standard_D4s_v5"
  node_count            = 2
  mode                  = "User"
  vnet_subnet_id        = azurerm_subnet.main["apps"].id
  tags                  = local.tags
}
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.name}-aks"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "aks" {
  name                       = "control-plane"
  target_resource_id         = azurerm_kubernetes_cluster.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  enabled_log { category_group = "allLogs" }
}
output "pls_name" { value = "pls-${var.name}" }
output "expected_pls_id" { value = "/subscriptions/${data.azurerm_client_config.main.subscription_id}/resourceGroups/${azurerm_kubernetes_cluster.main.node_resource_group}/providers/Microsoft.Network/privateLinkServices/pls-${var.name}" }
output "private_link_region" { value = var.location }
