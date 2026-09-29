# Azure Arc-enabled SQL Server
# Arc SQL Server registration requires an on-premises SQL Server with the Arc agent.
# This creates the Azure-side infrastructure; registration uses: az sql server-arc create

resource "azurerm_log_analytics_workspace" "this" {
  name                = local.log_workspace_name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

# Arc SQL instance — represented via ARM deployment
resource "azurerm_resource_group_template_deployment" "arc_sql" {
  name                = "arc-sql-deployment"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources      = []
    outputs = {
      note = {
        type  = "string"
        value = "Arc SQL Server registration: az sql server-arc create --name <name> --resource-group <rg>"
      }
    }
  })
}
