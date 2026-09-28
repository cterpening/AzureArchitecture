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

@description('Container image (without registry prefix)')
param containerImage string = 'nginx:latest'

@description('Container CPU cores')
param containerCpu string = '1.0'

@description('Container memory in GB')
param containerMemoryGb string = '1.5'

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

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
var acrName = 'acr${projectName}${resourceSuffix}'
var identityName = 'id-${projectName}-aci-${resourceSuffix}'
var vnetName = 'vnet-${projectName}-${environment}-${resourceSuffix}'
var aciWebName = 'aci-web-${projectName}-${environment}-${resourceSuffix}'

// ---------------------------------------------------------------------------
// Log Analytics
// ---------------------------------------------------------------------------

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

// ---------------------------------------------------------------------------
// User-Assigned Identity
// ---------------------------------------------------------------------------

resource aciIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: commonTags
}

// ---------------------------------------------------------------------------
// Container Registry
// ---------------------------------------------------------------------------

resource acr 'Microsoft.ContainerRegistry/registries@2023-01-01-preview' = {
  name: acrName
  location: location
  tags: commonTags
  sku: { name: 'Standard' }
  identity: { type: 'SystemAssigned' }
  properties: { adminUserEnabled: false }
}

// ---------------------------------------------------------------------------
// Virtual Network (ACI subnet delegation)
// ---------------------------------------------------------------------------

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: { addressPrefixes: ['10.0.0.0/16'] }
    subnets: [
      {
        name: 'snet-aci'
        properties: {
          addressPrefix: '10.0.1.0/24'
          delegations: [
            {
              name: 'aci'
              properties: {
                serviceName: 'Microsoft.ContainerInstance/containerGroups'
              }
            }
          ]
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Container Group — web workload (VNet-injected)
// ---------------------------------------------------------------------------

resource aciWeb 'Microsoft.ContainerInstance/containerGroups@2023-05-01' = {
  name: aciWebName
  location: location
  tags: commonTags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${aciIdentity.id}': {}
    }
  }
  properties: {
    osType: 'Linux'
    restartPolicy: 'OnFailure'
    ipAddress: {
      type: 'Private'
      ports: [{ port: 80, protocol: 'TCP' }]
    }
    subnetIds: [
      { id: '${vnet.id}/subnets/snet-aci' }
    ]
    imageRegistryCredentials: [
      {
        server: acr.properties.loginServer
        identity: aciIdentity.id
      }
    ]
    containers: [
      {
        name: 'web'
        properties: {
          image: '${acr.properties.loginServer}/${containerImage}'
          resources: {
            requests: {
              cpu: json(containerCpu)
              memoryInGB: json(containerMemoryGb)
            }
          }
          ports: [{ port: 80, protocol: 'TCP' }]
          environmentVariables: [
            { name: 'ENVIRONMENT', value: environment }
          ]
        }
      }
    ]
    diagnostics: {
      logAnalytics: {
        workspaceId: logAnalytics.properties.customerId
        workspaceKey: logAnalytics.listKeys().primarySharedKey
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output webContainerGroupName string = aciWeb.name
output acrLoginServer string = acr.properties.loginServer
output aciSubnetId string = '${vnet.id}/subnets/snet-aci'
output logAnalyticsWorkspaceId string = logAnalytics.id
