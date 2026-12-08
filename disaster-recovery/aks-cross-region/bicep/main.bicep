@description('Primary Azure region')
param locationPrimary string = 'eastus'
@description('Secondary Azure region')
param locationSecondary string = 'westus2'
param environment string = 'dev'
param workload string = 'aks-dr'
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
var acrName = replace('acr${workload}${environment}', '-', '')
var lawName = 'law-${workload}-${environment}'
var tmName = 'tm-${workload}-${environment}'
var uidName = 'uid-${workload}-${environment}'

resource uid 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: uidName
  location: locationPrimary
  tags: tags
}

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: acrName
  location: locationPrimary
  tags: tags
  sku: {
    name: 'Premium'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    adminUserEnabled: false
  }
}

resource acrReplica 'Microsoft.ContainerRegistry/registries/replications@2023-07-01' = {
  parent: acr
  name: locationSecondary
  location: locationSecondary
  properties: {
    regionEndpointEnabled: true
    zoneRedundancy: 'Disabled'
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

resource tm 'Microsoft.Network/trafficManagerProfiles@2022-04-01' = {
  name: tmName
  location: 'global'
  tags: tags
  properties: {
    trafficRoutingMethod: 'Priority'
    dnsConfig: {
      relativeName: '${workload}-${environment}'
      ttl: 30
    }
    monitorConfig: {
      protocol: 'HTTPS'
      port: 443
      path: '/health'
      intervalInSeconds: 30
      timeoutInSeconds: 10
      toleratedNumberOfFailures: 3
    }
  }
}

resource diagAcr 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-acr'
  scope: acr
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'ContainerRegistryRepositoryEvents'
        enabled: true
      }
      {
        category: 'ContainerRegistryLoginEvents'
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

resource diagTm 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-tm'
  scope: tm
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'ProbeHealthStatusEvents'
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

output acrLoginServer string = acr.properties.loginServer
output tmFqdn string = tm.properties.dnsConfig.fqdn
output uidPrincipalId string = uid.properties.principalId
