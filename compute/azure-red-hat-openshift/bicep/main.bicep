// =============================================================================
// Azure Red Hat OpenShift
// =============================================================================

@minLength(2)
@maxLength(12)
param projectName string
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'
param location string = resourceGroup().location
param resourceSuffix string = ''
param owner string = 'Platform-Team'
param costCenter string = 'Platform'
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30
param vnetAddressSpace string = '10.50.0.0/16'
param masterSubnetPrefix string = '10.50.0.0/23'
param workerSubnetPrefix string = '10.50.2.0/23'
param workerVmSize string = 'Standard_D4s_v3'
param workerCount int = 3
@secure()
param aroPullSecret string = '{}'

var suffix = resourceSuffix != '' ? resourceSuffix : uniqueString(resourceGroup().id)
var shortSuffix = take(suffix, 6)
var aroName = 'aro-${projectName}-${environment}-${shortSuffix}'
var vnetName = 'vnet-${projectName}-${environment}-${shortSuffix}'
var logName = 'log-${projectName}-${environment}-${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressSpace]
    }
    subnets: [
      {
        name: 'snet-master'
        properties: {
          addressPrefix: masterSubnetPrefix
          privateLinkServiceNetworkPolicies: 'Disabled'
        }
      }
      {
        name: 'snet-worker'
        properties: {
          addressPrefix: workerSubnetPrefix
        }
      }
    ]
  }
}

resource aroCluster 'Microsoft.RedHatOpenShift/openShiftClusters@2023-09-04' = {
  name: aroName
  location: location
  tags: commonTags
  properties: {
    clusterProfile: {
      domain: '${projectName}${shortSuffix}'
      version: '4.13.40'
      pullSecret: aroPullSecret
    }
    networkProfile: {
      podCidr: '10.128.0.0/14'
      serviceCidr: '172.30.0.0/16'
    }
    masterProfile: {
      vmSize: 'Standard_D8s_v3'
      subnetId: '${vnet.id}/subnets/snet-master'
    }
    workerProfiles: [
      {
        name: 'worker'
        vmSize: workerVmSize
        subnetId: '${vnet.id}/subnets/snet-worker'
        diskSizeGB: 128
        count: workerCount
      }
    ]
    apiserverProfile: {
      visibility: 'Public'
    }
    ingressProfiles: [
      {
        name: 'default'
        visibility: 'Public'
      }
    ]
  }
}

output aroConsoleUrl string = aroCluster.properties.consoleProfile.url
output aroApiServerUrl string = aroCluster.properties.apiserverProfile.url
