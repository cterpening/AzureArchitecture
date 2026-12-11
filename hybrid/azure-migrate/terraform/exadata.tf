variable "exadata_target" {
  description = "Optional database VM cluster on an entitled Oracle Database@Azure Exadata infrastructure and an existing delegated client subnet."
  type = object({
    name      = string, cloudExadataInfrastructureId = string, cpuCoreCount = number, displayName = string
    giVersion = string, hostname = string, sshPublicKeys = list(string), subnetId = string, vnetId = string
    dbServers = list(string), licenseModel = string, dataStoragePercentage = number, isLocalBackupEnabled = bool
  })
  default = null
  validation {
    condition = var.exadata_target == null ? true : (
      can(regex("(?i)/providers/Oracle.Database/cloudExadataInfrastructures/[^/]+$", var.exadata_target.cloudExadataInfrastructureId)) &&
      startswith(lower(var.exadata_target.subnetId), "${lower(var.exadata_target.vnetId)}/subnets/") &&
      var.exadata_target.cpuCoreCount > 0 && length(var.exadata_target.sshPublicKeys) > 0 &&
      length(var.exadata_target.dbServers) > 0 && length(distinct(var.exadata_target.dbServers)) == length(var.exadata_target.dbServers) &&
      contains(["LicenseIncluded", "BringYourOwnLicense"], var.exadata_target.licenseModel) &&
      contains([35, 40, 60, 80], var.exadata_target.dataStoragePercentage)
    )
    error_message = "Specify an existing Exadata infrastructure, distinct DB servers, positive core count, license model, DATA split and a subnet of the client VNet."
  }
}

resource "azurerm_resource_group_template_deployment" "exadata_target" {
  count               = var.exadata_target == null ? 0 : 1
  name                = "oracle-exadata-target"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../oracle/exadata.json")
  parameters_content = jsonencode({
    cluster  = { value = var.exadata_target }
    location = { value = var.location }
    tags     = { value = local.tags }
  })
}
