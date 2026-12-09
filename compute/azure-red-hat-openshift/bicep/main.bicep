@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'aro'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Internal'

@description('ARO cluster domain prefix')
param domain string = 'arodev'

@minLength(1)
@description('OpenShift version returned by az aro get-versions for the deployment region')
param openShiftVersion string

@minValue(3)
@maxValue(50)
@description('Initial ARO worker count from the workload sizing plan.')
param workerCount int = 3

@minLength(1)
@description('Initial worker VM SKU supported by ARO in this region.')
param workerVmSize string = 'Standard_D4s_v3'

@description('Service principal client ID for ARO')
param spClientId string = '00000000-0000-0000-0000-000000000001'

@secure()
@description('Service principal client secret for ARO')
param spClientSecret string

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var vnetName = 'vnet-${workload}-${environment}'
var aroName = 'aro-${workload}-${environment}'

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'snet-master'
        properties: {
          addressPrefix: '10.0.0.0/23'
          serviceEndpoints: [
            {
              service: 'Microsoft.ContainerRegistry'
            }
          ]
          privateLinkServiceNetworkPolicies: 'Disabled'
        }
      }
      {
        name: 'snet-worker'
        properties: {
          addressPrefix: '10.0.2.0/23'
          serviceEndpoints: [
            {
              service: 'Microsoft.ContainerRegistry'
            }
          ]
        }
      }
    ]
  }
}

resource aroCluster 'Microsoft.RedHatOpenShift/openShiftClusters@2023-09-04' = {
  name: aroName
  location: location
  tags: tags
  properties: {
    clusterProfile: {
      domain: domain
      version: openShiftVersion
      fipsValidatedModules: 'Disabled'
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
        diskSizeGB: 128
        count: workerCount
        subnetId: '${vnet.id}/subnets/snet-worker'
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
    servicePrincipalProfile: {
      clientId: spClientId
      clientSecret: spClientSecret
    }
  }
}
