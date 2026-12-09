// Azure Container Registry Premium with Geo-Replication
// Pattern #141 — devops/acr-premium

@description('Azure region for primary deployment.')
param location string = 'eastus2'

@description('Environment tag value.')
param environment string = 'dev'

@description('Workload tag value.')
param workload string = 'acr'

@description('Owner tag value.')
param owner string = 'platform-team'

@description('Cost center tag value.')
param costCenter string = 'CC-000'

@description('Data classification tag value.')
param dataClassification string = 'Internal'

@description('Secondary replication locations.')
param geoReplicationLocations array = [
  'westus2'
  'northeurope'
]

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var acrName = toLower(replace('cr${workload}${environment}', '-', ''))
var workspaceName = 'log-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

module acrAvm 'br/public:avm/res/container-registry/registry:0.13.3' = {
  name: 'avm-${uniqueString(deployment().name, acrName, 'acr')}'
  params: {
    name: acrName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    acrSku: 'Premium'
    acrAdminUserEnabled: false
    retentionPolicyStatus: 'disabled'
    retentionPolicyDays: 7
    exportPolicyStatus: 'enabled'
    azureADAuthenticationAsArmPolicyStatus: 'enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource acr 'Microsoft.ContainerRegistry/registries@2023-01-01-preview' existing = {
  name: acrName
}

resource acrReplications 'Microsoft.ContainerRegistry/registries/replications@2023-01-01-preview' = [
  for loc in geoReplicationLocations: {
    parent: acr
    name: loc
    location: loc
    tags: tags
    properties: {}
    dependsOn: [
      acrAvm
    ]
  }
]

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${acrName}'
  scope: acr
  properties: {
    workspaceId: logWorkspace.id
    logs: [
      {
        category: 'ContainerRegistryLoginEvents'
        enabled: true
      }
      {
        category: 'ContainerRegistryRepositoryEvents'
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
    acrAvm
  ]
}

output acrLoginServer string = acr.properties.loginServer
output acrId string = acr.id
