variable "factory_name" {
  description = "Globally unique factory name. Keep the deployed name during adoption."
  type        = string
  default     = null
}

variable "private_finance" {
  description = "Dedicated private finance network, Entra SQL server and ADLS account."
  type = object({
    storageName      = string
    sqlServerName    = string
    sqlAdminName     = string
    sqlAdminObjectId = string
    networkCidr      = string
  })
  default = null
  validation {
    condition = var.private_finance == null ? true : (
      can(regex("^[a-z0-9]{3,24}$", var.private_finance.storageName)) &&
      can(cidrnetmask(var.private_finance.networkCidr)) &&
      try(tonumber(split("/", var.private_finance.networkCidr)[1]) <= 27, false)
    )
    error_message = "Supply a globally unique storage name and an IPv4 network with room for two private subnets (/27 or larger)."
  }
}

resource "azurerm_resource_group_template_deployment" "private_finance" {
  count               = var.private_finance == null ? 0 : 1
  name                = "finance-private-ingestion"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../hardened/deployment.json")
  parameters_content = jsonencode({
    factoryName = { value = module.factory_main.resource.name }
    principalId = { value = module.factory_main.resource.identity[0].principal_id }
    location    = { value = azurerm_resource_group.main.location }
    tags        = { value = local.tags }
    config      = { value = var.private_finance }
  })
}
