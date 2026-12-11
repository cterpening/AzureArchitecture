@description('Location of the existing client virtual network and Atlas endpoint service.')
@allowed(['eastus2', 'westeurope'])
param region string
param clusterName string
param subnetId string
@description('Atlas-managed Private Link Service ARM ID from the prepare step.')
param atlasServiceResourceId string
param atlasServiceName string
param environment string
param owner string
param costCenter string

resource endpoint 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: 'pe-${clusterName}'
  location: region
  tags: { Environment: environment, Workload: clusterName, ManagedBy: 'Bicep', Owner: owner, CostCenter: costCenter, DataClassification: 'Confidential' }
  properties: {
    subnet: { id: subnetId }
    manualPrivateLinkServiceConnections: [{
      name: atlasServiceName
      properties: {
        privateLinkServiceId: atlasServiceResourceId
        requestMessage: 'Private database connectivity'
      }
    }]
  }
}
output endpointId string = endpoint.id
output nicId string = endpoint.properties.networkInterfaces[0].id
