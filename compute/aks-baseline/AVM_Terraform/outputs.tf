output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.aks.name
}

output "resource_group_id" {
  description = "ID of the resource group"
  value       = azurerm_resource_group.aks.id
}

output "cluster_name" {
  description = "Name of the AKS cluster"
  value       = module.cluster_aks.name
}

output "cluster_id" {
  description = "ID of the AKS cluster"
  value       = module.cluster_aks.resource_id
}

output "cluster_fqdn" {
  description = "FQDN of the AKS cluster"
  value       = module.cluster_aks.fqdn
}

output "cluster_private_fqdn" {
  description = "Private FQDN of the AKS cluster (if private cluster enabled)"
  value       = module.cluster_aks.private_fqdn
}

output "kube_config" {
  description = "Kubernetes configuration for kubectl access"
  value       = module.cluster_aks.kube_config
  sensitive   = true
}

output "kube_config_admin" {
  description = "Kubernetes admin configuration"
  value       = module.cluster_aks.kube_admin_config
  sensitive   = true
}

output "cluster_identity_principal_id" {
  description = "Principal ID of the cluster managed identity"
  value       = module.cluster_aks.identity_principal_id
}

output "cluster_identity_tenant_id" {
  description = "Tenant ID of the cluster managed identity"
  value       = module.cluster_aks.identity_tenant_id
}

output "kubelet_identity_object_id" {
  description = "Object ID of the kubelet managed identity"
  value       = module.cluster_aks.kubelet_identity.objectId
}

output "kubelet_identity_client_id" {
  description = "Client ID of the kubelet managed identity"
  value       = module.cluster_aks.kubelet_identity.clientId
}

output "node_resource_group" {
  description = "Name of the auto-generated resource group for AKS nodes"
  value       = module.cluster_aks.node_resource_group_name
}

output "vnet_id" {
  description = "ID of the virtual network"
  value       = azurerm_virtual_network.aks.id
}

output "vnet_name" {
  description = "Name of the virtual network"
  value       = azurerm_virtual_network.aks.name
}

output "system_node_subnet_id" {
  description = "ID of the system node subnet"
  value       = azurerm_subnet.system_nodes.id
}

output "user_node_subnet_id" {
  description = "ID of the user node subnet"
  value       = azurerm_subnet.user_nodes.id
}

output "pod_subnet_id" {
  description = "ID of the pod subnet"
  value       = azurerm_subnet.pods.id
}

output "acr_id" {
  description = "ID of the Azure Container Registry"
  value       = azurerm_container_registry.acr.id
}

output "acr_name" {
  description = "Name of the Azure Container Registry"
  value       = azurerm_container_registry.acr.name
}

output "acr_login_server" {
  description = "Login server URL for the Azure Container Registry"
  value       = azurerm_container_registry.acr.login_server
}

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = one(azurerm_log_analytics_workspace.main[*].id)
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = one(azurerm_log_analytics_workspace.main[*].name)
}

output "log_analytics_workspace_primary_key" {
  description = "Primary key for the Log Analytics workspace"
  value       = one(azurerm_log_analytics_workspace.main[*].primary_shared_key)
  sensitive   = true
}

output "oidc_issuer_url" {
  description = "OIDC issuer URL for workload identity"
  value       = module.cluster_aks.oidc_issuer_profile_issuer_url
}

output "key_vault_secrets_provider_identity" {
  description = "Identity of the Key Vault secrets provider (if enabled)"
  value       = var.enable_key_vault_secrets_provider ? { client_id = module.cluster_aks.key_vault_secrets_provider_identity.clientId, object_id = module.cluster_aks.key_vault_secrets_provider_identity.objectId, user_assigned_identity_id = module.cluster_aks.key_vault_secrets_provider_identity.resourceId } : null
}

output "get_credentials_command" {
  description = "Command to get AKS credentials"
  value       = "az aks get-credentials --resource-group ${azurerm_resource_group.aks.name} --name ${module.cluster_aks.name}"
}

output "acr_login_command" {
  description = "Command to login to ACR"
  value       = "az acr login --name ${azurerm_container_registry.acr.name}"
}

output "cluster_portal_url" {
  description = "Azure Portal URL for the AKS cluster"
  value       = "https://portal.azure.com/#@/resource${module.cluster_aks.resource_id}"
}
