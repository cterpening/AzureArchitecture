param acrName string
param location string
param sku string
param tags object

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: acrName
  location: location
  sku: {
    name: sku
  }
  properties: {
    adminUserEnabled: false
  }
  tags: tags
}

output acrId string = acr.id
output acrName string = acr.name
