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

@description('Optional private financial-services cluster and two-way peering to an existing firewall hub.')
param financialServices {
  hub_vnet_id: string
  firewall_private_ip: string
  cluster_principal_id: string
  aro_provider_principal_id: string
}?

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
var hubId = financialServices.?hub_vnet_id ?? resourceId('Microsoft.Network/virtualNetworks', 'unused')
var financialNet = financialServices != null

resource egressRoutes 'Microsoft.Network/routeTables@2024-05-01' = if (financialNet) {
  name: 'rt-${workload}-${environment}-egress'
  location: location
  tags: tags
  properties: {
    routes: [{ name: 'default-to-hub-firewall', properties: { addressPrefix: '0.0.0.0/0', nextHopType: 'VirtualAppliance', nextHopIpAddress: financialServices!.firewall_private_ip } }]
  }
}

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
          ...(financialNet ? { routeTable: { id: egressRoutes!.id } } : {})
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
          ...(financialNet ? { routeTable: { id: egressRoutes!.id } } : {})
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

resource toHub 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = if (financialNet) {
  parent: vnet
  name: 'to-platform'
  properties: { remoteVirtualNetwork: { id: hubId }, allowVirtualNetworkAccess: true, allowForwardedTraffic: true }
}
module hubReturn 'finance-hub.bicep' = if (financialNet) {
  name: 'aro-finance-return-peering'
  scope: resourceGroup(split(hubId, '/')[2], split(hubId, '/')[4])
  params: { hubName: last(split(hubId, '/')), spokeId: vnet.id, peeringName: 'to-${vnetName}' }
}
var networkRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4d97b98b-1d4f-4787-a291-c67834d212e7')
var networkPrincipals = financialNet ? [financialServices!.cluster_principal_id, financialServices!.aro_provider_principal_id] : []
resource financeGrants 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for principal in networkPrincipals: {
  scope: vnet
  name: guid(vnet.id, principal, networkRole)
  properties: {
    principalId: length(union(networkPrincipals, [])) == 2 ? principal : fail('Supply both distinct service principal object IDs.')
    principalType: 'ServicePrincipal'
    roleDefinitionId: networkRole
  }
}]

resource aroCluster 'Microsoft.RedHatOpenShift/openShiftClusters@2023-09-04' = {
  name: aroName
  location: location
  tags: tags
  properties: {
    clusterProfile: {
      domain: domain
      version: openShiftVersion
      fipsValidatedModules: financialNet ? 'Enabled' : 'Disabled'
    }
    networkProfile: {
      ...(financialNet ? { outboundType: 'UserDefinedRouting' } : {})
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
      visibility: financialNet ? 'Private' : 'Public'
    }
    ingressProfiles: [
      {
        name: 'default'
        visibility: financialNet ? 'Private' : 'Public'
      }
    ]
    servicePrincipalProfile: {
      clientId: spClientId
      clientSecret: spClientSecret
    }
  }
  dependsOn: [toHub, hubReturn, financeGrants]
}
