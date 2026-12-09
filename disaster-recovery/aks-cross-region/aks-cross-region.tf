# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "primary" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_resource_group" "secondary" {
  name     = local.secondary_group_name
  location = var.location_secondary
  tags     = local.tags

  lifecycle {
    precondition {
      condition     = lower(local.secondary_group_name) != lower(local.resource_group_name)
      error_message = "The primary and secondary resource groups must have different names in the subscription."
    }
    precondition {
      condition     = lower(var.location_secondary) != lower(var.location)
      error_message = "The regional AKS and registry replicas require two distinct Azure locations."
    }
  }
}

resource "azurerm_container_registry" "main" {
  name                = replace("acr${var.workload}${var.environment}", "-", "")
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  sku                 = "Premium"
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }

  georeplications {
    global_endpoint_routing_enabled = false
    location                        = var.location_secondary
    zone_redundancy_enabled         = false
  }
}

resource "azurerm_kubernetes_cluster" "primary" {
  name                = "aks-${var.workload}-primary-${var.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  dns_prefix          = "${var.workload}-primary"
  kubernetes_version  = var.cluster_versions.blue
  tags                = local.tags

  oidc_issuer_enabled = false

  node_provisioning_profile {
    mode = "Manual"
  }

  default_node_pool {
    orchestrator_version = var.cluster_versions.blue
    name                 = "systempool"
    node_count           = 3
    vm_size              = "Standard_D4s_v3"
    zones                = ["1", "2", "3"]
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.main.id]
  }
}

resource "azurerm_kubernetes_cluster" "secondary" {
  name                = "aks-${var.workload}-secondary-${var.environment}"
  location            = azurerm_resource_group.secondary.location
  resource_group_name = azurerm_resource_group.secondary.name
  dns_prefix          = "${var.workload}-secondary"
  kubernetes_version  = var.cluster_versions.green
  tags                = local.tags

  oidc_issuer_enabled = false

  node_provisioning_profile {
    mode = "Manual"
  }

  default_node_pool {
    orchestrator_version = var.cluster_versions.green
    name                 = "systempool"
    node_count           = 3
    vm_size              = "Standard_D4s_v3"
    zones                = ["1", "2", "3"]
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.main.id]
  }
}

resource "azurerm_traffic_manager_profile" "main" {
  name                   = "tm-${var.workload}-${var.environment}"
  resource_group_name    = azurerm_resource_group.primary.name
  traffic_routing_method = "Priority"
  tags                   = local.tags

  dns_config {
    relative_name = "${var.workload}-${var.environment}"
    ttl           = 30
  }

  monitor_config {
    protocol                     = "HTTPS"
    port                         = 443
    path                         = "/health"
    interval_in_seconds          = 30
    timeout_in_seconds           = 10
    tolerated_number_of_failures = 3
  }
}
# ACR's authorization mode and the AKS-created kubelet identities are returned by ARM.
# Using the identities created by AKS preserves existing clusters and node pools.
data "azapi_resource" "registry_access" {
  type                   = "Microsoft.ContainerRegistry/registries@2025-11-01"
  resource_id            = azurerm_container_registry.main.id
  response_export_values = ["properties.roleAssignmentMode"]
}

data "azapi_resource" "cluster_access" {
  for_each = {
    primary   = azurerm_kubernetes_cluster.primary.id
    secondary = azurerm_kubernetes_cluster.secondary.id
  }
  type                   = "Microsoft.ContainerService/managedClusters@2025-07-01"
  resource_id            = each.value
  response_export_values = ["properties.identityProfile.kubeletidentity.objectId"]
}

resource "azurerm_role_assignment" "kubelet_pull" {
  for_each             = data.azapi_resource.cluster_access
  scope                = azurerm_container_registry.main.id
  role_definition_name = try(jsondecode(data.azapi_resource.registry_access.output).properties.roleAssignmentMode, null) == "AbacRepositoryPermissions" ? "Container Registry Repository Reader" : "AcrPull"
  principal_id         = jsondecode(each.value.output).properties.identityProfile.kubeletidentity.objectId
  principal_type       = "ServicePrincipal"
}

resource "azurerm_traffic_manager_external_endpoint" "ingress" {
  for_each = var.ingress_targets == null ? {} : {
    primary   = { hostname = var.ingress_targets.primary, priority = 1 }
    secondary = { hostname = var.ingress_targets.secondary, priority = 2 }
  }
  name       = each.key
  profile_id = azurerm_traffic_manager_profile.main.id
  target     = each.value.hostname
  priority   = each.value.priority
}
