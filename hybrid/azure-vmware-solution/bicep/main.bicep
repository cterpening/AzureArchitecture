@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'prod'

@description('Azure region (must have AVS quota)')
param location string = resourceGroup().location

@description('Resource suffix')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 90

@description('AVS host SKU')
@allowed(['av36', 'av36p', 'av52'])
param avsSku string = 'av36'

@description('Management cluster host count (min 3)')
param managementClusterSize int = 3

@description('Non-overlapping /22 CIDR for AVS management network')
param networkSubnetCidr string = '192.168.48.0/22'

@description('Owner tag value')
param owner string = 'Infra-Team'

@description('Cost center tag value')
param costCenter string = 'Infrastructure'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var avsPrivateCloudName = 'avs-${projectName}-${environment}-${resourceSuffix}'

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

// Azure VMware Solution Private Cloud
// NOTE: Requires quota approval and AV36/AV36P hosts.
// Deployment is ~4 hours. Not deployable in standard sandbox subscriptions.
resource avsPrivateCloud 'Microsoft.AVS/privateClouds@2022-05-01' = {
  name: avsPrivateCloudName
  location: location
  tags: commonTags
  sku: {
    name: avsSku
  }
  properties: {
    networkBlock: networkSubnetCidr
    managementCluster: {
      clusterSize: managementClusterSize
    }
  }
}

output avsPrivateCloudId string = avsPrivateCloud.id
output logAnalyticsWorkspaceId string = logAnalytics.id
