# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_resource_group_template_deployment" "nexus_network_fabric_controller" {
  name                = "nexus-nfc"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.ManagedNetworkFabric/networkFabricControllers"
        apiVersion = "2023-06-15"
        name       = "nfc-${var.workload}-${local.environment}"
        location   = local.location
        tags       = local.tags
        properties = {
          infrastructureExpressRouteConnections = []
          workloadExpressRouteConnections       = []
          managedResourceGroupConfiguration = {
            name     = "mrg-${var.workload}-${local.environment}"
            location = local.location
          }
        }
      }
    ]
    outputs = {}
  })
}

resource "azurerm_resource_group_template_deployment" "nexus_cluster" {
  name                = "nexus-cluster"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.NetworkCloud/clusters"
        apiVersion = "2023-07-01"
        name       = "nexus-cluster-${local.environment}"
        location   = local.location
        tags       = local.tags
        extendedLocation = {
          name = "placeholder-custom-location"
          type = "CustomLocation"
        }
        properties = {
          clusterType     = "SingleRack"
          clusterVersion  = "3.12.0"
          networkFabricId = "[resourceId('Microsoft.ManagedNetworkFabric/networkFabricControllers', 'nfc-${var.workload}-${local.environment}')]"
          aggregatorOrSingleRackDefinition = {
            networkRackId                     = "placeholder-rack-id"
            rackSerialNumber                  = "AA1234"
            rackSkuId                         = "compute-rack-sku"
            storageApplianceConfigurationData = []
            bareMetalMachineConfigurationData = []
          }
        }
      }
    ]
    outputs = {}
  })

  depends_on = [azurerm_resource_group_template_deployment.nexus_network_fabric_controller]
}