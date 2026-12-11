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
  default = "tenant-gateway"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,22}[a-z0-9]$", var.name))
    error_message = "Use a lowercase DNS label of 4 to 24 characters."
  }
}
variable "location" {
  type    = string
  default = "eastus2"
}
variable "admin_group_id" {
  type        = string
  description = "Microsoft Entra group for platform administrators of this cluster."
  validation {
    condition     = can(regex("(?i)^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$", var.admin_group_id))
    error_message = "Supply the object ID of the platform administrators group."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags = merge({
    Environment        = "dev"
    Workload           = "multitenant-gateway"
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
  }, var.tags)
}
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.name}"
  location = var.location
  tags     = local.tags
}
resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.name}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.85.0.0/16"]
  tags                = local.tags
}
resource "azurerm_subnet" "nodes" {
  name                 = "nodes"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.85.4.0/22"]
}
resource "azurerm_subnet" "gateway" {
  name                 = "gateway"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.85.2.0/24"]
  delegation {
    name = "application-gateway"
    service_delegation {
      name    = "Microsoft.ServiceNetworking/trafficControllers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}
resource "azurerm_user_assigned_identity" "cluster" {
  name                = "id-${var.name}-cluster"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}
resource "azurerm_role_assignment" "cluster_network" {
  scope                = azurerm_subnet.nodes.id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_user_assigned_identity.cluster.principal_id
  principal_type       = "ServicePrincipal"
}
resource "azurerm_kubernetes_cluster" "main" {
  name                                = "aks-${var.name}"
  location                            = azurerm_resource_group.main.location
  resource_group_name                 = azurerm_resource_group.main.name
  dns_prefix                          = var.name
  node_resource_group                 = "rg-${var.name}-nodes"
  private_cluster_enabled             = true
  private_cluster_public_fqdn_enabled = false
  local_account_disabled              = true
  oidc_issuer_enabled                 = true
  workload_identity_enabled           = true
  role_based_access_control_enabled   = true
  azure_active_directory_role_based_access_control {
    admin_group_object_ids = [var.admin_group_id]
    azure_rbac_enabled     = false
  }
  node_provisioning_profile {
    mode               = "Manual"
    default_node_pools = "None"
  }
  default_node_pool {
    name           = "system"
    vm_size        = "Standard_D4s_v5"
    node_count     = 2
    vnet_subnet_id = azurerm_subnet.nodes.id
    max_pods       = 30
  }
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.cluster.id]
  }
  network_profile {
    network_plugin = "azure"
    network_policy = "calico"
    service_cidr   = "10.92.0.0/16"
    dns_service_ip = "10.92.0.10"
  }
  tags       = local.tags
  depends_on = [azurerm_role_assignment.cluster_network]
}
resource "azurerm_user_assigned_identity" "controller" {
  name                = "id-${var.name}-alb"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}
resource "azurerm_federated_identity_credential" "controller" {
  name                      = "alb-controller"
  user_assigned_identity_id = azurerm_user_assigned_identity.controller.id
  issuer                    = azurerm_kubernetes_cluster.main.oidc_issuer_url
  audience                  = ["api://AzureADTokenExchange"]
  subject                   = "system:serviceaccount:azure-alb-system:alb-controller-sa"
}
resource "azurerm_role_assignment" "controller" {
  for_each = {
    manager = { scope = azurerm_resource_group.main.id, role = "AppGw for Containers Configuration Manager" }
    subnet  = { scope = azurerm_subnet.gateway.id, role = "Network Contributor" }
    nodes   = { scope = azurerm_kubernetes_cluster.main.node_resource_group_id, role = "Reader" }
  }
  scope                = each.value.scope
  role_definition_name = each.value.role
  principal_id         = azurerm_user_assigned_identity.controller.principal_id
  principal_type       = "ServicePrincipal"
}
resource "azurerm_application_load_balancer" "main" {
  name                = "agc-${var.name}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}
resource "azurerm_application_load_balancer_frontend" "public" {
  name                         = "public"
  application_load_balancer_id = azurerm_application_load_balancer.main.id
  tags                         = local.tags
}
resource "azurerm_application_load_balancer_subnet_association" "gateway" {
  name                         = "gateway"
  application_load_balancer_id = azurerm_application_load_balancer.main.id
  subnet_id                    = azurerm_subnet.gateway.id
  tags                         = local.tags
}
resource "azurerm_web_application_firewall_policy" "main" {
  name                = "waf-${var.name}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  policy_settings {
    enabled = true
    mode    = "Prevention"
  }
  managed_rules {
    managed_rule_set {
      type    = "Microsoft_DefaultRuleSet"
      version = "2.1"
    }
  }
  tags = local.tags
}
resource "azurerm_application_load_balancer_security_policy" "main" {
  name                               = "waf"
  location                           = azurerm_resource_group.main.location
  application_load_balancer_id       = azurerm_application_load_balancer.main.id
  web_application_firewall_policy_id = azurerm_web_application_firewall_policy.main.id
  tags                               = local.tags
}
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.name}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "services" {
  for_each                   = { aks = azurerm_kubernetes_cluster.main.id, agc = azurerm_application_load_balancer.main.id }
  name                       = "platform-logs"
  target_resource_id         = each.value
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  enabled_log { category_group = "allLogs" }
}
output "gateway_id" { value = azurerm_application_load_balancer.main.id }
output "frontend_hostname" { value = azurerm_application_load_balancer_frontend.public.fully_qualified_domain_name }
output "waf_id" { value = azurerm_web_application_firewall_policy.main.id }
output "controller_client_id" { value = azurerm_user_assigned_identity.controller.client_id }
