@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'iot-team@example.com'
@description('Cost center')
param costCenter string = 'CC-IOT-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'digital-twins'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module digitalTwinsAvm 'br/public:avm/res/digital-twins/digital-twins-instance:0.5.0' = {
  name: 'avm-${uniqueString(deployment().name, 'adt-${environment}', 'digitalTwins')}'
  params: {
    name: 'adt-${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource digitalTwins 'Microsoft.DigitalTwins/digitalTwinsInstances@2023-01-31' existing = {
  name: 'adt-${environment}'
}

resource evhNamespace 'Microsoft.EventHub/namespaces@2023-01-01-preview' = {
  name: 'evhns-adt-${environment}'
  location: location
  tags: tags
  sku: { name: 'Standard', tier: 'Standard', capacity: 1 }
}

resource evh 'Microsoft.EventHub/namespaces/eventhubs@2023-01-01-preview' = {
  parent: evhNamespace
  name: 'evh-adt-events'
  properties: {
    partitionCount: 2
    messageRetentionInDays: 1
  }
}

output adtHostname string = digitalTwins.properties.hostName
