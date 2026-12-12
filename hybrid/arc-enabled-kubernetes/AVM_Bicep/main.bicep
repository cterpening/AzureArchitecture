@description('Project name (max 14 chars, lowercase alphanumeric)')
@maxLength(14)
param projectName string

@description('Deployment environment')
param environment string

@description('Azure region')
param location string

@description('Base64-encoded public key certificate for the Arc agent')
@secure()
param agentPublicKeyCertificate string = ''

@description('Optional public Git release containing reviewed platform and application Radius manifests.')
param adaptiveDelivery object = {}

module adaptive '../bicep/adaptive-apps.bicep' = if (!empty(adaptiveDelivery)) {
  name: 'adaptive-dispatch-${uniqueString(resourceGroup().id)}'
  params: { clusterName: arcCluster.name, settings: adaptiveDelivery }
  dependsOn: [ fluxExtensionAvm ]
}

@description('Log Analytics retention in days')
param logRetentionDays int = 30

@description('Workload owner')
param owner string

@description('Cost center')
param costCenter string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var resourceSuffix = substring(uniqueString(resourceGroup().id, projectName), 0, 6)

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'law-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource arcCluster 'Microsoft.Kubernetes/connectedClusters@2024-01-01' = {
  name: 'arc-k8s-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    agentPublicKeyCertificate: agentPublicKeyCertificate
    distribution: 'generic'
    infrastructure: 'generic'
  }
}

module fluxExtensionAvm 'br/public:avm/res/kubernetes-configuration/extension:0.4.0' = {
  name: 'avm-${uniqueString(deployment().name, 'flux-ext', 'fluxExtension')}'
  params: {
    clusterName: arcCluster.name
    clusterType: 'connectedCluster'
    name: 'flux-ext'
    extensionType: 'microsoft.flux'
    releaseTrain: 'stable'
    enableTelemetry: enableAvmTelemetry
  }
}

resource diagnosticSetting 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-arc-${resourceSuffix}'
  scope: arcCluster
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'AuditAdmin'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
      {
        category: 'Guard'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
  }
}

output resourceGroupName string = resourceGroup().name
output arcClusterId string = arcCluster.id
output arcClusterName string = arcCluster.name
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
