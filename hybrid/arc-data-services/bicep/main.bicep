@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'arc-data'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Internal'

@description('Custom location resource ID for Arc-enabled Kubernetes')
param customLocationId string = 'placeholder-custom-location'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var logName = 'log-${workload}-${environment}'
var dcName = 'arc-dc-${workload}-${environment}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource arcDataController 'Microsoft.AzureArcData/dataControllers@2023-03-15-preview' = {
  name: dcName
  location: location
  tags: tags
  extendedLocation: {
    name: customLocationId
    type: 'CustomLocation'
  }
  properties: {
    infrastructure: 'other'
    settings: {
      controller: {
        logs: {
          workerNodeLogsPort: 5558
        }
      }
    }
  }
  dependsOn: [
    logAnalytics
  ]
}
