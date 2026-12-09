resource "azurerm_container_registry" "main" {
  name                = local.acr_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Premium"
  admin_enabled       = false
  tags                = local.common_tags
}

resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = data.azapi_resource.kubelet_identity.output.properties.identityProfile.kubeletidentity.objectId
}

# Read the kubelet identity assigned by AKS before granting access to ACR.
data "azapi_resource" "kubelet_identity" {
  type                   = "Microsoft.ContainerService/managedClusters@2025-01-01"
  resource_id            = azurerm_kubernetes_cluster.main.id
  response_export_values = ["properties.identityProfile.kubeletidentity.objectId"]
}
