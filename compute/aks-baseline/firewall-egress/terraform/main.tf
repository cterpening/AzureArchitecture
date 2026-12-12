terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

data "azurerm_client_config" "current" {}

variable "location" {
  type    = string
  default = "eastus2"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload_https_hosts" {
  description = "Exact public DNS names that the sample workloads may reach on HTTPS port 443."
  type        = set(string)
  default     = []
  validation {
    condition = alltrue([for host in var.workload_https_hosts :
      length(host) <= 253 && alltrue([for label in split(".", host) : length(label) <= 63]) &&
      can(regex("^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$", host))
    ])
    error_message = "Use lowercase DNS hostnames without wildcards, schemes, paths or ports."
  }
}

variable "enable_monitoring" {
  description = "Send the hub firewall's application rule logs to Log Analytics."
  type        = bool
  default     = true
}

variable "silk_placement" {
  description = "Private source SQL address, Echo clone SQL address and clone's local availability zone."
  type        = object({ source_sql_ip = string, clone_sql_ip = string, zone = string })
  default     = null
  validation {
    condition = var.silk_placement == null ? true : (
      contains(["1", "2", "3"], var.silk_placement.zone) &&
      var.silk_placement.source_sql_ip != var.silk_placement.clone_sql_ip &&
      alltrue([for ip in [var.silk_placement.source_sql_ip, var.silk_placement.clone_sql_ip] :
        can(cidrnetmask(format("%s/32", ip))) && can(regex("^(10\\.|192\\.168\\.|172\\.(1[6-9]|2[0-9]|3[01])\\.)", ip))
      ])
    )
    error_message = "Supply two distinct private IPv4 addresses and an availability zone of 1, 2 or 3."
  }
}

locals {
  silk_ips = var.silk_placement == null ? {} : { source = var.silk_placement.source_sql_ip, clone = var.silk_placement.clone_sql_ip }
}

variable "enable_gpu_inference" {
  description = "Create one dedicated NVIDIA T4 user node with AKS-installed drivers."
  type        = bool
  default     = false
}

locals {
  prefix      = "aks-egress-${var.environment}"
  node_prefix = "10.61.1.0/24"
  tags = {
    Environment        = var.environment
    Workload           = "aks-firewall-egress"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
    ManagedBy          = "Terraform"
  }
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${local.prefix}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "network" {
  for_each            = { hub = "10.60.0.0/16", spoke = "10.61.0.0/16" }
  name                = "vnet-${local.prefix}-${each.key}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  address_space       = [each.value]
  tags                = local.tags
}

resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  name                      = "hub-to-spoke"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.network["hub"].name
  remote_virtual_network_id = azurerm_virtual_network.network["spoke"].id
  allow_forwarded_traffic   = true
}

resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  name                      = "spoke-to-hub"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.network["spoke"].name
  remote_virtual_network_id = azurerm_virtual_network.network["hub"].id
  allow_forwarded_traffic   = true
  depends_on                = [azurerm_virtual_network_peering.hub_to_spoke]
}

resource "azurerm_subnet" "firewall" {
  name                 = "AzureFirewallSubnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.network["hub"].name
  address_prefixes     = ["10.60.0.0/26"]
}

resource "azurerm_subnet" "nodes" {
  name                 = "snet-aks"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.network["spoke"].name
  address_prefixes     = [local.node_prefix]
}

resource "azurerm_public_ip" "firewall" {
  name                = "pip-${local.prefix}-fw"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku                 = "Standard"
  allocation_method   = "Static"
  tags                = local.tags
}

resource "azurerm_firewall_policy" "egress" {
  name                = "policy-${local.prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_firewall_policy_rule_collection_group" "egress" {
  name               = "aks-egress"
  firewall_policy_id = azurerm_firewall_policy.egress.id
  priority           = 100

  dynamic "network_rule_collection" {
    for_each = local.silk_ips
    content {
      name     = "silk-${network_rule_collection.key}"
      priority = network_rule_collection.key == "source" ? 110 : 111
      action   = network_rule_collection.key == "source" ? "Deny" : "Allow"
      rule {
        name                  = "sql-${network_rule_collection.key}"
        protocols             = ["TCP"]
        source_addresses      = [local.node_prefix]
        destination_addresses = [network_rule_collection.value]
        destination_ports     = ["1433"]
      }
    }
  }

  application_rule_collection {
    name     = "node-egress"
    priority = 100
    action   = "Allow"
    rule {
      name                  = "aks-platform"
      source_addresses      = [local.node_prefix]
      destination_fqdn_tags = ["AzureKubernetesService"]
      protocols {
        type = "Http"
        port = 80
      }
      protocols {
        type = "Https"
        port = 443
      }
    }
    dynamic "rule" {
      for_each = var.enable_gpu_inference ? [1] : []
      content {
        name              = "gpu-driver-https"
        source_addresses  = [local.node_prefix]
        destination_fqdns = ["nvidia.github.io", "us.download.nvidia.com", "download.docker.com"]
        protocols {
          type = "Https"
          port = 443
        }
      }
    }
    dynamic "rule" {
      for_each = length(var.workload_https_hosts) > 0 ? [1] : []
      content {
        name              = "workload-https"
        source_addresses  = [local.node_prefix]
        destination_fqdns = var.workload_https_hosts
        protocols {
          type = "Https"
          port = 443
        }
      }
    }
  }
}

resource "azurerm_firewall" "hub" {
  name                = "afw-${local.prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku_name            = "AZFW_VNet"
  sku_tier            = "Standard"
  firewall_policy_id  = azurerm_firewall_policy.egress.id
  tags                = local.tags
  ip_configuration {
    name                 = "egress"
    subnet_id            = azurerm_subnet.firewall.id
    public_ip_address_id = azurerm_public_ip.firewall.id
  }
}

resource "azurerm_route_table" "nodes" {
  name                          = "rt-${local.prefix}-nodes"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = var.location
  bgp_route_propagation_enabled = false
  tags                          = local.tags
  dynamic "route" {
    for_each = local.silk_ips
    content {
      name                   = "silk-${route.key}"
      address_prefix         = "${route.value}/32"
      next_hop_type          = "VirtualAppliance"
      next_hop_in_ip_address = azurerm_firewall.hub.ip_configuration[0].private_ip_address
    }
  }
  route {
    name                   = "default-to-hub"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_firewall.hub.ip_configuration[0].private_ip_address
  }
}

resource "azurerm_subnet_route_table_association" "nodes" {
  subnet_id      = azurerm_subnet.nodes.id
  route_table_id = azurerm_route_table.nodes.id
}

resource "azurerm_user_assigned_identity" "cluster" {
  name                = "id-${local.prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  tags                = local.tags
}

resource "azurerm_role_assignment" "network" {
  for_each             = { spoke = azurerm_virtual_network.network["spoke"].id, routes = azurerm_route_table.nodes.id }
  scope                = each.value
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_user_assigned_identity.cluster.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_kubernetes_cluster" "private" {
  name                                = local.prefix
  resource_group_name                 = azurerm_resource_group.main.name
  location                            = var.location
  dns_prefix                          = local.prefix
  private_cluster_enabled             = true
  private_cluster_public_fqdn_enabled = false
  local_account_disabled              = true
  oidc_issuer_enabled                 = false
  tags                                = local.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.cluster.id]
  }
  azure_active_directory_role_based_access_control {
    tenant_id          = data.azurerm_client_config.current.tenant_id
    azure_rbac_enabled = true
  }
  node_provisioning_profile {
    mode               = "Manual"
    default_node_pools = "None"
  }
  default_node_pool {
    name           = "system"
    node_count     = 2
    vm_size        = "Standard_D4s_v5"
    vnet_subnet_id = azurerm_subnet.nodes.id
  }
  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    outbound_type       = "userDefinedRouting"
    load_balancer_sku   = "standard"
    pod_cidr            = "10.244.0.0/16"
    service_cidr        = "10.96.0.0/16"
    dns_service_ip      = "10.96.0.10"
  }
  depends_on = [
    azurerm_subnet_route_table_association.nodes,
    azurerm_virtual_network_peering.spoke_to_hub,
    azurerm_firewall_policy_rule_collection_group.egress,
    azurerm_role_assignment.network,
  ]
}

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-${local.prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_kubernetes_cluster_node_pool" "inference" {
  count                 = var.enable_gpu_inference ? 1 : 0
  kubernetes_cluster_id = azurerm_kubernetes_cluster.private.id
  name                  = "gput4"
  vm_size               = "Standard_NC4as_T4_v3"
  mode                  = "User"
  node_count            = 1
  os_sku                = "Ubuntu"
  gpu_driver            = "Install"
  vnet_subnet_id        = azurerm_subnet.nodes.id
  node_labels           = { accelerator = "nvidia-gpu" }
  node_taints           = ["nvidia.com/gpu=true:NoSchedule"]
  tags                  = local.tags
}

resource "azurerm_kubernetes_cluster_node_pool" "silk" {
  count                 = var.silk_placement == null ? 0 : 1
  kubernetes_cluster_id = azurerm_kubernetes_cluster.private.id
  name                  = "silkinfer"
  vm_size               = "Standard_D4s_v5"
  mode                  = "User"
  node_count            = 1
  os_sku                = "Ubuntu"
  zones                 = [var.silk_placement.zone]
  vnet_subnet_id        = azurerm_subnet.nodes.id
  node_labels           = { workload = "silk-inference" }
  node_taints           = ["workload=silk-inference:NoSchedule"]
  tags                  = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "firewall" {
  count                          = var.enable_monitoring ? 1 : 0
  name                           = "firewall-applications"
  target_resource_id             = azurerm_firewall.hub.id
  log_analytics_workspace_id     = azurerm_log_analytics_workspace.main[0].id
  log_analytics_destination_type = "Dedicated"
  enabled_log { category = "AZFWApplicationRule" }
  dynamic "enabled_log" {
    for_each = var.silk_placement == null ? [] : [1]
    content { category = "AZFWNetworkRule" }
  }
}

output "cluster_name" { value = azurerm_kubernetes_cluster.private.name }
output "resource_group_name" { value = azurerm_resource_group.main.name }
output "firewall_public_ip" { value = azurerm_public_ip.firewall.ip_address }
