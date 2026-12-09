# Role Assignments for AKS
# Role Assignment: AKS to ACR
resource "azurerm_role_assignment" "aks_acr" {
  principal_id                     = module.cluster_aks.kubelet_identity.objectId
  role_definition_name             = "AcrPull"
  scope                            = azurerm_container_registry.acr.id
  skip_service_principal_aad_check = true
}

# Role Assignment: AKS to Virtual Network (for network operations)
resource "azurerm_role_assignment" "aks_network" {
  principal_id                     = module.cluster_aks.identity_principal_id
  role_definition_name             = "Network Contributor"
  scope                            = azurerm_virtual_network.aks.id
  skip_service_principal_aad_check = true
}
