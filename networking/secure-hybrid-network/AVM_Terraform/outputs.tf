# Resource Group
output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_location" {
  description = "Location of the resource group"
  value       = azurerm_resource_group.main.location
}

# Virtual Network
output "vnet_id" {
  description = "ID of the virtual network"
  value       = azurerm_virtual_network.main.id
}

output "vnet_name" {
  description = "Name of the virtual network"
  value       = azurerm_virtual_network.main.name
}

output "vnet_address_space" {
  description = "Address space of the virtual network"
  value       = azurerm_virtual_network.main.address_space
}

# Subnets
output "gateway_subnet_id" {
  description = "ID of the Gateway subnet"
  value       = azurerm_subnet.gateway.id
}

output "firewall_subnet_id" {
  description = "ID of the Azure Firewall subnet"
  value       = azurerm_subnet.firewall.id
}

output "dmz_subnet_id" {
  description = "ID of the DMZ subnet"
  value       = azurerm_subnet.dmz.id
}

output "internal_subnet_id" {
  description = "ID of the Internal subnet"
  value       = azurerm_subnet.internal.id
}

output "bastion_subnet_id" {
  description = "ID of the Azure Bastion subnet"
  value       = var.enable_bastion ? azurerm_subnet.bastion[0].id : null
}

# VPN Gateway
output "vpn_gateway_id" {
  description = "ID of the VPN Gateway"
  value       = azurerm_virtual_network_gateway.vpn.id
}

output "vpn_gateway_name" {
  description = "Name of the VPN Gateway"
  value       = azurerm_virtual_network_gateway.vpn.name
}

output "vpn_gateway_public_ip" {
  description = "Public IP address of the VPN Gateway"
  value       = azurerm_public_ip.vpn_gateway.ip_address
}

output "vpn_gateway_public_ip_secondary" {
  description = "Secondary public IP address of the VPN Gateway (if active-active)"
  value       = var.enable_active_active_vpn ? azurerm_public_ip.vpn_gateway_secondary[0].ip_address : null
}

output "vpn_connection_id" {
  description = "ID of the VPN connection"
  value       = azurerm_virtual_network_gateway_connection.onpremises.id
}

# Azure Firewall
output "firewall_id" {
  description = "ID of the Azure Firewall"
  value       = azurerm_firewall.main.id
}

output "firewall_name" {
  description = "Name of the Azure Firewall"
  value       = azurerm_firewall.main.name
}

output "firewall_public_ip" {
  description = "Public IP address of the Azure Firewall"
  value       = azurerm_public_ip.firewall.ip_address
}

output "firewall_private_ip" {
  description = "Private IP address of the Azure Firewall"
  value       = azurerm_firewall.main.ip_configuration[0].private_ip_address
}

# Azure Bastion
output "bastion_id" {
  description = "ID of the Azure Bastion"
  value       = var.enable_bastion ? azurerm_bastion_host.main[0].id : null
}

output "bastion_name" {
  description = "Name of the Azure Bastion"
  value       = var.enable_bastion ? azurerm_bastion_host.main[0].name : null
}

output "bastion_dns_name" {
  description = "DNS name of the Azure Bastion"
  value       = var.enable_bastion ? azurerm_bastion_host.main[0].dns_name : null
}

# Network Security Groups
output "dmz_nsg_id" {
  description = "ID of the DMZ Network Security Group"
  value       = azurerm_network_security_group.dmz.id
}

output "internal_nsg_id" {
  description = "ID of the Internal Network Security Group"
  value       = azurerm_network_security_group.internal.id
}

# Route Tables
output "dmz_route_table_id" {
  description = "ID of the DMZ Route Table"
  value       = azurerm_route_table.dmz.id
}

output "internal_route_table_id" {
  description = "ID of the Internal Route Table"
  value       = azurerm_route_table.internal.id
}

# Monitoring
output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics Workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics Workspace"
  value       = one(azurerm_log_analytics_workspace.main[*].name)
}

output "network_watcher_id" {
  description = "ID of the Network Watcher"
  value       = var.enable_network_watcher ? one(azurerm_network_watcher.main[*].id) : null
}

# Deployment Instructions
output "deployment_instructions" {
  description = "Instructions for completing the deployment"
  value       = <<-EOT
    Secure Hybrid Network Deployment Complete!
    
    Next Steps:
    1. Configure On-Premises VPN Device:
       - VPN Gateway Public IP: ${azurerm_public_ip.vpn_gateway.ip_address}
       - Shared Key: (stored in terraform.tfstate - keep secure)
       - Use the Azure Portal to download device-specific configuration
    
    2. Verify VPN Connection:
       az network vpn-connection show \
         --name ${azurerm_virtual_network_gateway_connection.onpremises.name} \
         --resource-group ${azurerm_resource_group.main.name}
    
    3. Test Connectivity:
       - Deploy test VMs in DMZ and Internal subnets
       - Use Azure Bastion for secure access${var.enable_bastion ? " (${azurerm_bastion_host.main[0].dns_name})" : ""}
       - Test connectivity between on-premises and Azure
    
    4. Configure Firewall Rules:
       - Review and customize firewall policy rules
       - Add application-specific rules as needed
       - Monitor firewall logs in Log Analytics
    
    5. Enable Monitoring:
       - Review metric alerts in Azure Monitor
       - Configure action groups for notifications
       - Set up dashboards in Log Analytics
    
    6. Security Hardening:
       - Review NSG rules and adjust as needed
       - Enable DDoS Protection if not already enabled
       - Implement Azure Policy for governance
    
    Resources Created:
    - Virtual Network: ${azurerm_virtual_network.main.name}
    - VPN Gateway: ${azurerm_virtual_network_gateway.vpn.name}
    - Azure Firewall: ${azurerm_firewall.main.name}
    - Azure Bastion: ${var.enable_bastion ? azurerm_bastion_host.main[0].name : "Not deployed"}
    - Log Analytics: ${coalesce(one(azurerm_log_analytics_workspace.main[*].name), "disabled")}
    
    For more information, see the README.md and ARCHITECTURE.md files.
  EOT
}
