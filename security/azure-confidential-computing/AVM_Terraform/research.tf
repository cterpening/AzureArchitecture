variable "research_export" {
  description = "Configure private research and release storage and container-scoped access for existing identities."
  type = object({
    releaseSubnetId  = string
    blobDnsZoneId    = string
    auditWorkspaceId = string
    principals = object({
      owner = string, researcher = string, reviewer = string, publisher = string, consumer = string
    })
  })
  default = null

  validation {
    condition = var.research_export == null ? true : (
      length(distinct([for id in values(var.research_export.principals) : lower(id)])) == 5 &&
      alltrue([for id in values(var.research_export.principals) : can(regex("(?i)^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$", id))])
    )
    error_message = "Supply five different Entra object IDs for the research roles."
  }
}

resource "azurerm_resource_group_template_deployment" "research_export" {
  count               = var.research_export == null ? 0 : 1
  name                = "controlled-research-export"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../research/deployment.json")
  parameters_content = jsonencode({
    settings         = { value = var.research_export }
    researchSubnetId = { value = azurerm_subnet.confidential.id }
    location         = { value = azurerm_resource_group.main.location }
    tags             = { value = local.tags }
  })
}
