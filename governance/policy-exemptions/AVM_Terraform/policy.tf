# Create a policy assignment at RG scope for the built-in Audit VMs
# with disk encryption policy, then grant a time-limited exemption
data "azurerm_subscription" "current" {}

module "audit_disk_encryption" {
  source  = "Azure/avm-ptn-policyassignment/azurerm"
  version = "0.2.2"

  name                 = "audit-vm-disk-enc-${var.environment}"
  scope                = azurerm_resource_group.main.id
  location             = azurerm_resource_group.main.location
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/0961003e-5a0a-4549-abde-af6a37f2724d"
  display_name         = "Audit VMs without disk encryption"
  description          = "Audit policy requiring disk encryption on all VMs."
  enable_telemetry     = var.enable_avm_telemetry
}

resource "azurerm_resource_group_policy_exemption" "dev_exemption" {
  name                 = "exempt-dev-vm-disk-enc"
  resource_group_id    = azurerm_resource_group.main.id
  policy_assignment_id = module.audit_disk_encryption.resource_id
  exemption_category   = "Waiver"
  display_name         = "Dev environment waiver — disk encryption not required"
  description          = "Temporary waiver for dev environment during migration. Expires ${var.exemption_expiry_date}."
  expires_on           = var.exemption_expiry_date
}
