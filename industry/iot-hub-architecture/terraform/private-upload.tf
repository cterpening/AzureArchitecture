variable "private_upload" {
  description = "Optional private device upload path. Apply with activate=false before switching the IoT Hub upload configuration."
  type = object({
    storage_name          = string
    virtual_network_id    = string
    endpoint_subnet_id    = string
    gateway_subnet_id     = string
    gateway_host          = string
    gateway_identity_id   = string
    certificate_secret_id = string
    activate              = optional(bool, false)
  })
  default = null
  validation {
    condition = var.private_upload == null ? true : (
      can(regex("^[a-z0-9]{3,24}$", var.private_upload.storage_name)) &&
      can(regex("^[a-zA-Z0-9.-]+[.][a-zA-Z]+$", var.private_upload.gateway_host)) &&
      startswith(var.private_upload.endpoint_subnet_id, "${var.private_upload.virtual_network_id}/subnets/") &&
      startswith(var.private_upload.gateway_subnet_id, "${var.private_upload.virtual_network_id}/subnets/") &&
      var.private_upload.endpoint_subnet_id != var.private_upload.gateway_subnet_id
    )
    error_message = "Supply a storage name, gateway DNS name and separate endpoint and application gateway subnets in the same VNet."
  }
}

locals {
  activate_private_upload = try(var.private_upload.activate, false)
}

data "azurerm_storage_account" "private_upload" {
  count               = local.activate_private_upload ? 1 : 0
  name                = var.private_upload.storage_name
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_resource_group_template_deployment" "private_upload" {
  count               = var.private_upload == null ? 0 : 1
  name                = "private-device-uploads"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../private-upload/network.json")
  parameters_content = jsonencode({
    location            = { value = var.location }
    storageName         = { value = var.private_upload.storage_name }
    hubId               = { value = azurerm_iothub.main.id }
    hubPrincipalId      = { value = azurerm_iothub.main.identity[0].principal_id }
    virtualNetworkId    = { value = var.private_upload.virtual_network_id }
    endpointSubnetId    = { value = var.private_upload.endpoint_subnet_id }
    gatewaySubnetId     = { value = var.private_upload.gateway_subnet_id }
    gatewayHost         = { value = var.private_upload.gateway_host }
    gatewayIdentityId   = { value = var.private_upload.gateway_identity_id }
    certificateSecretId = { value = var.private_upload.certificate_secret_id }
    tags                = { value = local.common_tags }
  })
}
