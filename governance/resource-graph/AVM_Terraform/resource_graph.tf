module "shared_query" {
  source  = "Azure/avm-res-resourcegraph-query/azurerm"
  version = "0.2.0"

  name                = local.shared_query_name
  location            = local.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  query_string        = "Resources | where type =~ 'microsoft.compute/virtualmachines' | project name, location, resourceGroup, tags | order by name asc"
  description         = "List all VMs with location, resource group, and tags"
  enable_telemetry    = var.enable_avm_telemetry
}

# Azure Resource Graph — Shared KQL query

# Resource Graph shared queries are stored as Microsoft.ResourceGraph/queries
resource "azurerm_resource_group_template_deployment" "resource_graph_query" {
  name                = "resource-graph-query-deployment"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  depends_on          = [module.shared_query]

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources      = []
    outputs = {
      queryId = {
        type  = "string"
        value = "[resourceId('Microsoft.ResourceGraph/queries', '${local.shared_query_name}')]"
      }
    }
  })
}
