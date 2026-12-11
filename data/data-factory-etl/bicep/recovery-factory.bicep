param name string
param location string
param primaryFactory string
param primaryRegion string
param tags object

var regionalName = toLower(location) == toLower(primaryRegion) || toLower(name) == toLower(primaryFactory)
  ? fail('Regional replay requires distinct factory names and Azure regions.')
  : name

resource factory 'Microsoft.DataFactory/factories@2018-06-01' = {
  name: regionalName
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {}
}

output factoryName string = factory.name
