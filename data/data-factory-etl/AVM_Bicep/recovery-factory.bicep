param name string
param location string
param primaryFactory string
param primaryRegion string
param tags object
param enableAvmTelemetry bool = false

var regionalName = toLower(location) == toLower(primaryRegion) || toLower(name) == toLower(primaryFactory)
  ? fail('Regional replay requires distinct factory names and Azure regions.')
  : name

module factory 'br/public:avm/res/data-factory/factory:0.14.0' = {
  name: 'finance-recovery-factory-avm'
  params: {
    name: regionalName
    location: location
    tags: tags
    managedIdentities: { systemAssigned: true }
    enableTelemetry: enableAvmTelemetry
  }
}

output factoryName string = factory.outputs.name
