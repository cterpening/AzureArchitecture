using 'main.bicep'

param projectName = 'meshdemo'
param environment = 'dev'
param resourceSuffix = 'sample'
param deployFabricCapacity = false
param federatedProduct = {
  storageAccountName: 'meshproductexample'
  workspaceId: '00000000-0000-0000-0000-000000000011'
  identityPrincipalId: '00000000-0000-0000-0000-000000000022'
  producerGroupId: '00000000-0000-0000-0000-000000000033'
  publisherSubnetId: '/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/rg-publisher/providers/Microsoft.Network/virtualNetworks/publisher/subnets/ingestion'
}
