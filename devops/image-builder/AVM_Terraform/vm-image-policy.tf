variable "approved_image_versions" {
  description = "Approved major, minor and patch versions of this starter's image. An empty list disables the policy."
  type        = list(object({ major = number, minor = number, patch = number }))
  default     = []
  nullable    = false
  validation {
    condition = try(alltrue(flatten([
      for v in var.approved_image_versions : [
        for n in [v.major, v.minor, v.patch] : n == floor(n) && n >= 0 && n <= 2147483647
      ]
    ])), false)
    error_message = "Every version component must be an integer from 0 to 2147483647."
  }
}

variable "vm_image_policy_effect" {
  description = "Audit or deny resource-group VMs that do not use an approved image version."
  type        = string
  default     = "Audit"
  validation {
    condition     = contains(["Audit", "Deny"], var.vm_image_policy_effect)
    error_message = "Choose Audit or Deny."
  }
}

locals {
  gallery_policy = jsondecode(file("${path.module}/../terraform/gallery-policy.json"))
}

resource "azurerm_policy_definition" "gallery_versions" {
  count        = length(var.approved_image_versions) > 0 ? 1 : 0
  name         = "approved-vm-images-${substr(sha256(azurerm_resource_group.main.id), 0, 12)}"
  display_name = "Require approved gallery image versions for ${azurerm_resource_group.main.name}"
  policy_type  = "Custom"
  mode         = "All"
  parameters   = jsonencode(local.gallery_policy.parameters)
  policy_rule  = jsonencode(local.gallery_policy.policyRule)
}

resource "azurerm_resource_group_policy_assignment" "gallery_versions" {
  count                = length(var.approved_image_versions) > 0 ? 1 : 0
  name                 = "approved-vm-images"
  resource_group_id    = azurerm_resource_group.main.id
  policy_definition_id = azurerm_policy_definition.gallery_versions[0].id
  parameters = jsonencode({
    effect = { value = var.vm_image_policy_effect }
    allowedImageIds = { value = [
      for v in var.approved_image_versions : "${azurerm_shared_image.ubuntu.id}/versions/${v.major}.${v.minor}.${v.patch}"
    ] }
  })
}
