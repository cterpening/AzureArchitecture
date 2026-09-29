@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'iot-team@example.com'
@description('Cost center')
param costCenter string = 'CC-IOT-001'

var tags = {
  Environment: environment
  Workload: 'digital-twins'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource digitalTwins 'Microsoft.DigitalTwins/digitalTwinsInstances@2023-01-31' = {
  name: 'adt-${environment}'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {}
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
