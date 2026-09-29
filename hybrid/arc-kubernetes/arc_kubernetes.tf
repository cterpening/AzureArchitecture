# Azure Arc-enabled Kubernetes
# The Arc connected cluster resource (azurerm_arc_kubernetes_cluster) requires
# the on-premises cluster agent to be running. This IaC creates the Azure-side
# representation; the agent is installed via: az connectedk8s connect

resource "azurerm_log_analytics_workspace" "this" {
  name                = local.log_workspace_name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

# Arc Connected Cluster — Azure-side representation
# Actual cluster registration requires: az connectedk8s connect --name <name> --resource-group <rg>
# Arc cluster registration requires a real agent certificate from an on-premises cluster.
# For CI/CD validation purposes, we use an ARM template deployment to represent the resource.
resource "azurerm_resource_group_template_deployment" "arc_cluster" {
  name                = "arc-cluster-deployment"
  resource_group_name = azurerm_resource_group.this.name
  deployment_mode     = "Incremental"

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources      = []
    outputs = {
      arcClusterName = {
        type  = "string"
        value = local.arc_cluster_name
      }
      note = {
        type  = "string"
        value = "Arc cluster registration requires: az connectedk8s connect --name <name> --resource-group <rg>"
      }
    }
  })
}
