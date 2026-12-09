# Azure Blueprints — Blueprint definition
# Note: Azure Blueprints is deprecated (final retirement January 31, 2027); use Bicep/Terraform directly
# azurerm_blueprint_definition and azurerm_blueprint_assignment require subscription scope
# This pattern documents the concept using an ARM template deployment

resource "azurerm_resource_group_template_deployment" "blueprint_meta" {
  name                = "blueprints-metadata"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources      = []
    outputs = {
      blueprintName = {
        type  = "string"
        value = local.blueprint_name
      }
      note = {
        type  = "string"
        value = "Azure Blueprints is deprecated. Migrate to Bicep or Terraform."
      }
    }
  })
}
