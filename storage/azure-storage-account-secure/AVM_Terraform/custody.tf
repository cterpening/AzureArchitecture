variable "custody" {
  description = "Optional evidence container retention and the existing Entra principals for collection and independent verification."
  type = object({
    retention_days      = number
    writer_principal_id = string
    reader_principal_id = string
  })
  default = null
  validation {
    condition = var.custody == null ? true : (
      var.custody.retention_days == floor(var.custody.retention_days) && var.custody.retention_days >= 1 && var.custody.retention_days <= 146000 &&
      lower(var.custody.writer_principal_id) != lower(var.custody.reader_principal_id) &&
      alltrue([for id in [var.custody.reader_principal_id, var.custody.writer_principal_id] : can(regex("(?i)^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", id))])
    )
    error_message = "Choose an integer retention of 1–146000 days and distinct Entra writer and reader object IDs."
  }
}

resource "azurerm_resource_group_template_deployment" "custody" {
  count               = var.custody == null ? 0 : 1
  name                = "evidence-custody"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../custody/resources.json")
  parameters_content = jsonencode({
    accountName       = { value = basename(module.storage_main.resource_id) }
    retentionDays     = { value = var.custody.retention_days }
    writerPrincipalId = { value = var.custody.writer_principal_id }
    readerPrincipalId = { value = var.custody.reader_principal_id }
  })
}
