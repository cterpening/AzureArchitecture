# Azure Resource Graph — Shared KQL query

# Resource Graph shared queries are stored as Microsoft.ResourceGraph/queries
resource "azurerm_resource_group_template_deployment" "resource_graph_query" {
  name                = "resource-graph-query-deployment"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.ResourceGraph/queries"
        apiVersion = "2020-04-01-preview"
        name       = local.shared_query_name
        location   = local.location
        tags       = local.tags
        properties = {
          query       = "Resources | where type =~ 'microsoft.compute/virtualmachines' | project name, location, resourceGroup, tags | order by name asc"
          description = "List all VMs with location, resource group, and tags"
        }
      }
    ]
    outputs = {
      queryId = {
        type  = "string"
        value = "[resourceId('Microsoft.ResourceGraph/queries', '${local.shared_query_name}')]"
      }
    }
  })
}
