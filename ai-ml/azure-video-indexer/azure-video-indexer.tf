# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_resource_group_template_deployment" "video_indexer" {
  name                = "video-indexer-deployment"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.VideoIndexer/accounts"
        apiVersion = "2024-01-01"
        name       = local.video_indexer_name
        location   = local.location
        identity = {
          type = "SystemAssigned"
        }
        properties = {
          tenantId = "[subscription().tenantId]"
        }
        tags = local.tags
      }
    ]
  })
}
