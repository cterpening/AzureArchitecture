# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_resource_group_template_deployment" "arc_data_controller" {
  name                = "arc-data-controller"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.AzureArcData/dataControllers"
        apiVersion = "2023-03-15-preview"
        name       = "arc-dc-${var.workload}-${local.environment}"
        location   = local.location
        extendedLocation = {
          name = "placeholder-custom-location"
          type = "CustomLocation"
        }
        properties = {
          infrastructure = "other"
          settings = {
            controller = {
              logs = {
                workerNodeLogsPort = 5558
              }
            }
          }
        }
      }
    ]
    outputs = {}
  })
}