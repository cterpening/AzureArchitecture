@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'prod'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 90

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
var hciClusterName = 'hci-${projectName}-${environment}-${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'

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

// Azure Stack HCI Cluster resource (Arc-registered cluster object)
// NOTE: Requires validated HCI hardware on-premises and Arc registration.
resource hciCluster 'Microsoft.AzureStackHCI/clusters@2023-02-01' = {
  name: hciClusterName
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {}
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
  }
}

output hciClusterId string = hciCluster.id
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
import { AksLocalSettings } from './aks-local.bicep'

@description('Optional AKS Arc workload cluster on a prepared Azure Local custom location.')
param aksLocal AksLocalSettings?

module edgeCluster './aks-local.bicep' = if (aksLocal != null) {
  name: 'azure-local-workload-cluster'
  params: { settings: aksLocal!, location: location, tags: commonTags }
}

import { SwitchlessSettings } from './switchless.bicep'
@description('Optional validated three- or four-node dual-link switchless deployment settings.')
param switchless SwitchlessSettings?
module physicalNetwork './switchless.bicep' = if (switchless != null) {
  name: 'azure-local-switchless'
  params: { clusterName: hciCluster.name, settings: switchless! }
}
