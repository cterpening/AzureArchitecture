variable "travel_booking" {
  description = "Authenticated legacy SOAP booking endpoint for the optional versioned travel API."
  type = object({
    legacyUrl      = string
    legacyAudience = string
  })
  default = null
  validation {
    condition = var.travel_booking == null ? true : (
      can(regex("^https://[^?@# ]+/[^?@# ]+$", var.travel_booking.legacyUrl)) &&
      try(length(trimspace(var.travel_booking.legacyAudience)) > 0, false)
    )
    error_message = "Supply an HTTPS SOAP endpoint without URL parameters and the backend's token audience."
  }
}

resource "azurerm_resource_group_template_deployment" "travel" {
  count               = var.travel_booking == null ? 0 : 1
  name                = "travel-booking-v1"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../travel/deployment.json")
  parameters_content = jsonencode({
    apimName    = { value = azurerm_api_management.main.name }
    config      = { value = var.travel_booking }
    apiDocument = { value = jsondecode(file("${path.module}/../travel/api.json")) }
    policy      = { value = file("${path.module}/../travel/policy.xml") }
  })
}
