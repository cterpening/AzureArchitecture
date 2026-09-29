@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'operator-nexus'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Internal'

@description('Custom location resource ID for Nexus cluster')
param customLocationId string = 'placeholder-custom-location'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var nfcName = 'nfc-${workload}-${environment}'
var clusterName = 'nexus-cluster-${environment}'

resource networkFabricController 'Microsoft.ManagedNetworkFabric/networkFabricControllers@2023-06-15' = {
  name: nfcName
  location: location
  tags: tags
  properties: {
    infrastructureExpressRouteConnections: []
    workloadExpressRouteConnections: []
    managedResourceGroupConfiguration: {
      name: 'mrg-${workload}-${environment}'
      location: location
    }
  }
}

resource nexusCluster 'Microsoft.NetworkCloud/clusters@2023-07-01' = {
  name: clusterName
  location: location
  tags: tags
  extendedLocation: {
    name: customLocationId
    type: 'CustomLocation'
  }
  properties: {
    clusterType: 'SingleRack'
    clusterVersion: '3.12.0'
    networkFabricId: networkFabricController.id
    aggregatorOrSingleRackDefinition: {
      networkRackId: 'placeholder-rack-id'
      rackSerialNumber: 'AA1234'
      rackSkuId: 'compute-rack-sku'
      storageApplianceConfigurationData: []
      bareMetalMachineConfigurationData: []
    }
  }
}
