# Azure Chaos Studio — Chaos experiment infrastructure
# Uses ARM template deployment since azurerm_chaos_studio_* resources require
# a target resource to already exist. We deploy a VNet + subnet as the target.

resource "azurerm_virtual_network" "this" {
  name                = local.vnet_name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "default" {
  name                 = "snet-default"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.0.1.0/24"]
}

# Chaos Studio experiment — deployed via ARM template
resource "azurerm_resource_group_template_deployment" "chaos_experiment" {
  name                = "chaos-experiment-deployment"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.Chaos/experiments"
        apiVersion = "2023-04-01-preview"
        name       = "exp-${var.workload}-${local.environment}"
        location   = local.location
        identity = {
          type = "SystemAssigned"
        }
        properties = {
          steps = [
            {
              name = "step1"
              branches = [
                {
                  name = "branch1"
                  actions = [
                    {
                      name     = "action1"
                      type     = "delay"
                      duration = "PT1M"
                    }
                  ]
                }
              ]
            }
          ]
          selectors = []
        }
      }
    ]
  })

  tags = local.tags
}
