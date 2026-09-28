@description('Project name for resource naming')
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

@description('Citus cluster admin password')
@secure()
param adminPassword string

@description('Coordinator vCore count')
param coordinatorVcores int = 2

@description('Coordinator storage quota in MB')
param coordinatorStorageMb int = 131072

@description('Worker node count')
param nodeCount int = 2

@description('Worker node vCore count')
param nodeVcores int = 2

@description('Worker node storage in MB')
param nodeStorageMb int = 131072

@description('Enable High Availability')
param haEnabled bool = false

@description('Owner tag value')
param owner string = 'Data-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var citusClusterName = 'citus-${projectName}-${environment}-${resourceSuffix}'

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

resource citusCluster 'Microsoft.DBforPostgreSQL/serverGroupsv2@2022-11-08' = {
  name: citusClusterName
  location: location
  tags: commonTags
  properties: {
    administratorLoginPassword: adminPassword
    coordinatorServerEdition: 'GeneralPurpose'
    coordinatorStorageQuotaInMb: coordinatorStorageMb
    coordinatorVCores: coordinatorVcores
    enableHa: haEnabled
    enableShardsOnCoordinator: false
    nodeCount: nodeCount
    nodeServerEdition: 'MemoryOptimized'
    nodeStorageQuotaInMb: nodeStorageMb
    nodeVCores: nodeVcores
    preferredPrimaryZone: '1'
    postgresqlVersion: '15'
    citusVersion: '12.1'
  }
}

resource firewallAzureServices 'Microsoft.DBforPostgreSQL/serverGroupsv2/firewallRules@2022-11-08' = {
  name: 'AllowAzureServices'
  parent: citusCluster
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

output citusClusterId string = citusCluster.id
output logAnalyticsWorkspaceId string = logAnalytics.id
