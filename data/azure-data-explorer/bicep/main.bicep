@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 30

@description('ADX SKU name')
param kustoSkuName string = 'Dev(No SLA)_Standard_D11_v2'

@description('ADX cluster capacity')
param kustoCapacity int = 1

@description('Owner tag value')
param owner string = 'Data-Team'

@description('Cost center tag value')
param costCenter string = 'Analytics'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var adxClusterName = 'adx${projectName}${environment}${resourceSuffix}'
var evhnsName = 'evhns-${projectName}-${environment}-${resourceSuffix}'
var storageAccountName = 'stadx${projectName}${resourceSuffix}'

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

resource adxCluster 'Microsoft.Kusto/clusters@2022-12-29' = {
  name: adxClusterName
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  sku: {
    name: kustoSkuName
    capacity: kustoCapacity
    tier: 'Basic'
  }
  properties: {
    enableStreamingIngest: true
    enablePurge: false
    enableDiskEncryption: false
    publicNetworkAccess: 'Enabled'
  }
}

resource dbTelemetry 'Microsoft.Kusto/clusters/databases@2022-12-29' = {
  name: 'telemetry'
  parent: adxCluster
  location: location
  kind: 'ReadWrite'
  properties: {
    hotCachePeriod: 'P7D'
    softDeletePeriod: 'P31D'
  }
}

resource dbLogs 'Microsoft.Kusto/clusters/databases@2022-12-29' = {
  name: 'logs'
  parent: adxCluster
  location: location
  kind: 'ReadWrite'
  properties: {
    hotCachePeriod: 'P3D'
    softDeletePeriod: 'P14D'
  }
}

resource evhNamespace 'Microsoft.EventHub/namespaces@2022-10-01-preview' = {
  name: evhnsName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
    tier: 'Standard'
    capacity: 1
  }
  identity: {
    type: 'SystemAssigned'
  }
}

resource evhTelemetry 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  name: 'telemetry-ingest'
  parent: evhNamespace
  properties: {
    partitionCount: 4
    messageRetentionInDays: 1
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2022-09-01' = {
  name: storageAccountName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    isHnsEnabled: true
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource adxDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-adx-${resourceSuffix}'
  scope: adxCluster
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'SucceededIngestion'
        enabled: true
      }
      {
        category: 'FailedIngestion'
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
}

output adxClusterUri string = adxCluster.properties.uri
output adxClusterId string = adxCluster.id
output eventhubNamespaceName string = evhNamespace.name
output storageAccountName string = storageAccount.name
output logAnalyticsWorkspaceId string = logAnalytics.id
