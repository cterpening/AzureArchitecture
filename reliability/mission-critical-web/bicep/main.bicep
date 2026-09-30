@description('Azure region — primary')
param locationPrimary string = 'eastus'
@description('Azure region — secondary')
param locationSecondary string = 'westus2'
param environment string = 'dev'
param workload string = 'mc-web'
param owner string = 'platform-team'
param costCenter string = 'CC-001'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}
var afdName = 'afd-${workload}-${environment}'
var lawName = 'law-${workload}-${environment}'
var cosmosName = 'cosmos-${workload}-${environment}'
var uidName = 'uid-${workload}-${environment}'

resource uid 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: uidName
  location: locationPrimary
  tags: tags
}

resource afd 'Microsoft.Cdn/profiles@2023-05-01' = {
  name: afdName
  location: 'global'
  tags: tags
  sku: {
    name: 'Premium_AzureFrontDoor'
  }
}

resource law 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: lawName
  location: locationPrimary
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

resource cosmos 'Microsoft.DocumentDB/databaseAccounts@2023-11-15' = {
  name: cosmosName
  location: locationPrimary
  tags: tags
  kind: 'GlobalDocumentDB'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    databaseAccountOfferType: 'Standard'
    enableMultipleWriteLocations: true
    consistencyPolicy: {
      defaultConsistencyLevel: 'BoundedStaleness'
      maxStalenessPrefix: 200
      maxIntervalInSeconds: 10
    }
    locations: [
      {
        locationName: locationPrimary
        failoverPriority: 0
        isZoneRedundant: true
      }
      {
        locationName: locationSecondary
        failoverPriority: 1
        isZoneRedundant: true
      }
    ]
  }
}

resource diagAfd 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-afd'
  scope: afd
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'FrontDoorAccessLog'
        enabled: true
      }
      {
        category: 'FrontDoorHealthProbeLog'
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

resource diagCosmos 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-cosmos'
  scope: cosmos
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'DataPlaneRequests'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'Requests'
        enabled: true
      }
    ]
  }
}

output afdId string = afd.id
output cosmosId string = cosmos.id
output uidPrincipalId string = uid.properties.principalId
