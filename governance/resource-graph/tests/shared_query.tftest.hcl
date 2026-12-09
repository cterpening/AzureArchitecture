mock_provider "azurerm" {}

run "default_vm_inventory" {
  command = plan

  assert {
    condition = (
      azurerm_resource_group.main.name == "rg-resource-graph-dev" &&
      azurerm_resource_group_template_deployment.resource_graph_query.name == "resource-graph-query-deployment" &&
      azurerm_resource_group_template_deployment.resource_graph_query.resource_group_name == azurerm_resource_group.main.name &&
      azurerm_resource_group_template_deployment.resource_graph_query.deployment_mode == "Incremental"
    )
    error_message = "Preserve the existing resource group and incremental ARM deployment."
  }

  assert {
    condition = one(jsondecode(azurerm_resource_group_template_deployment.resource_graph_query.template_content).resources) == {
      type       = "Microsoft.ResourceGraph/queries"
      apiVersion = "2024-04-01"
      name       = "query-resgraph-dev"
      location   = "eastus2"
      tags       = local.tags
      properties = {
        query       = "Resources | where type =~ 'microsoft.compute/virtualmachines' | project name, location, resourceGroup, tags | order by name asc"
        description = "List all VMs with location, resource group, and tags"
      }
    }
    error_message = "Deploy one shared query with the expected API, name, region, tags and ordered VM inventory."
  }

  assert {
    condition = (
      azurerm_user_assigned_identity.main[0].name == "id-resource-graph" &&
      azurerm_log_analytics_workspace.main[0].name == "log-resource-graph" &&
      azurerm_log_analytics_workspace.main[0].sku == "PerGB2018" &&
      azurerm_log_analytics_workspace.main[0].retention_in_days == 30
    )
    error_message = "Create the original optional identity and 30-day workspace at their existing addresses."
  }
}

run "custom_query_without_monitoring" {
  command = plan
  variables {
    environment       = "stage"
    workload          = "inventory"
    location          = "westus2"
    enable_monitoring = false
  }

  assert {
    condition = (
      length(azurerm_user_assigned_identity.main) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      output.resource_group_name == "rg-resource-graph-stage" &&
      one(jsondecode(azurerm_resource_group_template_deployment.resource_graph_query.template_content).resources).name == "query-inventory-stage" &&
      one(jsondecode(azurerm_resource_group_template_deployment.resource_graph_query.template_content).resources).location == "westus2" &&
      jsondecode(azurerm_resource_group_template_deployment.resource_graph_query.template_content).outputs.queryId.value == "[resourceId('Microsoft.ResourceGraph/queries', 'query-inventory-stage')]"
    )
    error_message = "Disabling monitoring must leave the renamed shared query in its configured location and preserve the ARM output."
  }
}
