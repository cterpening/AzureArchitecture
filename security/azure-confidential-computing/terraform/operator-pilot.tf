variable "operator_access" {
  description = "Optional Bastion pilot for a new password-disabled Linux guest. Use an Entra group and an existing Log Analytics workspace."
  type        = object({ group_id = string, workspace_id = string, bootstrap_public_key = string })
  default     = null
  validation {
    condition = var.operator_access == null ? true : (
      can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", var.operator_access.group_id)) &&
      can(regex("(?i)/providers/Microsoft.OperationalInsights/workspaces/[^/]+$", var.operator_access.workspace_id)) &&
      can(regex("^(ssh-rsa|ssh-ed25519) [A-Za-z0-9+/=]+", var.operator_access.bootstrap_public_key))
    )
    error_message = "Supply an Entra group object ID, a Log Analytics workspace and a bootstrap public key."
  }
}
resource "azurerm_subnet" "operator_bastion" {
  count                = var.operator_access == null ? 0 : 1
  name                 = "AzureBastionSubnet"
  address_prefixes     = ["10.0.2.0/26"]
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
}
resource "azurerm_network_security_group" "operator" {
  count               = var.operator_access == null ? 0 : 1
  name                = "nsg-operator-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
  security_rule {
    name                       = "AllowBastionSSH"
    priority                   = 100
    access                     = "Allow"
    direction                  = "Inbound"
    protocol                   = "Tcp"
    source_address_prefix      = one(azurerm_subnet.operator_bastion[0].address_prefixes)
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_range     = "22"
  }
  security_rule {
    name                       = "DenyOtherInbound"
    priority                   = 110
    access                     = "Deny"
    direction                  = "Inbound"
    protocol                   = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
  }
}
resource "azurerm_network_interface_security_group_association" "operator" {
  count                     = var.operator_access == null ? 0 : 1
  network_interface_id      = azurerm_network_interface.main.id
  network_security_group_id = azurerm_network_security_group.operator[0].id
}
resource "azurerm_resource_group_template_deployment" "operator" {
  count               = var.operator_access == null ? 0 : 1
  name                = "operator-guest-audit"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../operator-path/access.json")
  parameters_content = jsonencode({
    vmName          = { value = azurerm_linux_virtual_machine.sgx.name }
    nicName         = { value = azurerm_network_interface.main.name }
    bastionSubnetId = { value = azurerm_subnet.operator_bastion[0].id }
    operatorId      = { value = var.operator_access.group_id }
    workspaceId     = { value = var.operator_access.workspace_id }
    location        = { value = azurerm_resource_group.main.location }
    tags            = { value = local.tags }
  })
  depends_on = [azurerm_network_interface_security_group_association.operator]
}
