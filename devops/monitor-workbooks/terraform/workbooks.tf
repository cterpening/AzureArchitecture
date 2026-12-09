resource "azurerm_log_analytics_workspace" "main" {
  name                = local.workspace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_application_insights_workbook" "main" {
  name                = "a6b2e3c4-d5f6-7890-abcd-ef1234567890"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  display_name        = local.workbook_name
  tags                = local.tags

  data_json = jsonencode({
    version = "Notebook/1.0"
    items = [
      {
        type    = 1
        content = { json = "## Platform Health Overview\nThis workbook provides a centralised view of platform health metrics from Log Analytics." }
        name    = "title"
      },
      {
        type = 9
        content = {
          version = "KqlParameterItem/1.0"
          parameters = [
            {
              name         = "TimeRange"
              type         = 4
              value        = { durationMs = 3600000 }
              typeSettings = { selectableValues = [] }
            }
          ]
        }
        name = "parameters"
      }
    ]
    isLocked = false
  })
}
