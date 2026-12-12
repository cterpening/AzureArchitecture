output "resource_group_name" {
  description = "Name of the SAP resource group"
  value       = azurerm_resource_group.main.name
}

output "vnet_id" {
  description = "ID of the SAP virtual network"
  value       = azurerm_virtual_network.main.id
}

output "subnet_app_id" {
  description = "ID of the application tier subnet"
  value       = azurerm_subnet.app.id
}

output "subnet_db_id" {
  description = "ID of the database tier subnet"
  value       = azurerm_subnet.db.id
}

output "subnet_mgmt_id" {
  description = "ID of the management subnet"
  value       = azurerm_subnet.mgmt.id
}

output "proximity_placement_group_id" {
  description = "ID of the SAP proximity placement group"
  value       = azurerm_proximity_placement_group.main.id
}

output "ascs_vm_ids" {
  description = "IDs of the ASCS/ERS virtual machines"
  value       = azurerm_linux_virtual_machine.ascs[*].id
}

output "ascs_vm_private_ips" {
  description = "Private IP addresses of the ASCS/ERS virtual machines"
  value       = azurerm_network_interface.ascs[*].private_ip_address
}

output "ilb_ascs_private_ip" {
  description = "Private IP of the ASCS internal load balancer (HA only)"
  value       = var.enable_ha ? one([for f in data.azapi_resource.ascs_frontend[0].output.properties.frontendIPConfigurations : f.properties.privateIPAddress if f.name == "ascs-frontend"]) : null
}

output "app_vm_ids" {
  description = "IDs of the application server virtual machines"
  value       = [for vm in azurerm_linux_virtual_machine.app : vm.id]
}

output "app_vm_private_ips" {
  description = "Private IP addresses of the application server virtual machines"
  value       = [for nic in azurerm_network_interface.app : nic.private_ip_address]
}

output "hana_vm_ids" {
  description = "IDs of the HANA database virtual machines"
  value       = azurerm_linux_virtual_machine.hana[*].id
}

output "hana_vm_private_ips" {
  description = "Private IP addresses of the HANA virtual machines"
  value       = azurerm_network_interface.hana[*].private_ip_address
}

output "ilb_hana_private_ip" {
  description = "Private IP of the HANA internal load balancer (HA only)"
  value       = var.enable_ha ? data.azapi_resource.hana_frontend[0].output.properties.frontendIPConfigurations[0].properties.privateIPAddress : null
}

output "key_vault_id" {
  description = "ID of the SAP Key Vault"
  value       = azurerm_key_vault.main.id
}

output "key_vault_uri" {
  description = "URI of the SAP Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "anf_account_id" {
  description = "ID of the Azure NetApp Files account (ANF only)"
  value       = var.enable_anf ? azurerm_netapp_account.main[0].id : null
}
