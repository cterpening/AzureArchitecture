@description('Project name used in resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 30

@description('IoT Hub SKU')
@allowed(['F1', 'S1', 'S2', 'S3'])
param iotHubSku string = 'S1'

@description('Owner tag value')
param owner string = 'IoT-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var dtName = 'dt-${projectName}-${environment}-${resourceSuffix}'
var iotHubName = 'iot-${projectName}-${environment}-${resourceSuffix}'
var eventhubNsName = 'evhns-${projectName}-${environment}-${resourceSuffix}'
var eventhubName = 'evh-digitaltwins-${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

module digitalTwinsAvm 'br/public:avm/res/digital-twins/digital-twins-instance:0.5.0' = {
  name: 'avm-${uniqueString(deployment().name, dtName, 'digitalTwins')}'
  params: {
    name: dtName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource digitalTwins 'Microsoft.DigitalTwins/digitalTwinsInstances@2023-01-31' existing = {
  name: dtName
}

resource iotHub 'Microsoft.Devices/IotHubs@2022-04-30-preview' = {
  name: iotHubName
  location: location
  tags: commonTags
  sku: {
    name: iotHubSku
    capacity: 1
  }
  properties: {}
}

resource eventhubNamespace 'Microsoft.EventHub/namespaces@2022-10-01-preview' = {
  name: eventhubNsName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
    tier: 'Standard'
    capacity: 1
  }
}

resource eventhub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  name: eventhubName
  parent: eventhubNamespace
  properties: {
    partitionCount: 2
    messageRetentionInDays: 1
  }
}

resource dtDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${dtName}'
  scope: digitalTwins
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'DigitalTwinsOperation'
        enabled: true
      }
      {
        category: 'EventRoutesOperation'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
  dependsOn: [
    digitalTwinsAvm
  ]
}

output digitalTwinsId string = digitalTwins.id
output digitalTwinsHostName string = digitalTwins.properties.hostName
output iotHubId string = iotHub.id
output eventhubNamespaceId string = eventhubNamespace.id
output logAnalyticsWorkspaceId string = logAnalytics.id
