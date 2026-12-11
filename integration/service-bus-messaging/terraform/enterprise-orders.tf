variable "enterprise_orders" {
  description = "Existing API Management gateway and idempotent fulfilment API for the optional order workflow."
  type = object({
    apimName        = string
    eventTopicName  = string
    workflowName    = string
    backendUrl      = string
    backendAudience = string
  })
  default = null
  validation {
    condition = var.enterprise_orders == null ? true : (
      startswith(var.enterprise_orders.backendUrl, "https://") &&
      alltrue([for v in values(var.enterprise_orders) : try(length(trimspace(v)) > 0, false)])
    )
    error_message = "Supply all integration settings and an HTTPS fulfilment endpoint."
  }
}

resource "azurerm_resource_group_template_deployment" "enterprise_orders" {
  count               = var.enterprise_orders == null ? 0 : 1
  name                = "enterprise-orders"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../enterprise-orders/deployment.json")
  parameters_content = jsonencode({
    config        = { value = var.enterprise_orders }
    location      = { value = azurerm_resource_group.main.location }
    tags          = { value = local.common_tags }
    namespaceName = { value = local.sb_namespace_name }
    workflow      = { value = jsondecode(file("${path.module}/../enterprise-orders/workflow.json")) }
    apiDocument   = { value = jsondecode(file("${path.module}/../enterprise-orders/api.json")) }
    policy        = { value = file("${path.module}/../enterprise-orders/gateway.xml") }
  })
  depends_on = [azurerm_servicebus_queue.queues]
  lifecycle {
    precondition {
      condition     = alltrue([for queue in ["orders", "notifications"] : contains(keys(var.queues), queue)])
      error_message = "The enterprise order workflow requires the orders and notifications queues."
    }
  }
}
