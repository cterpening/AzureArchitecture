// Azure Network Watcher with virtual network flow logs
// Pattern #147 — networking/network-watcher

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'nwatcher'

@description('Owner tag.')
param owner string = 'network-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Maintain the original, already-existing NSG flow log instead of creating a VNet flow log.')
param useLegacyNsgFlowLog bool = false

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var nwName = 'nw-${workload}-${environment}'
var nsgName = 'nsg-${workload}-${environment}'
var storageName = toLower(take(replace('stnw${workload}${environment}', '-', ''), 24))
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

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
  }
}

resource nsg 'Microsoft.Network/networkSecurityGroups@2022-07-01' = {
  name: nsgName
  location: location
  tags: tags
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-10-01' = if (!useLegacyNsgFlowLog) {
  name: 'vnet-${workload}-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: ['10.0.0.0/16']
    }
    subnets: [
      {
        name: 'workload'
        properties: {
          addressPrefix: '10.0.1.0/24'
          networkSecurityGroup: { id: nsg.id }
        }
      }
    ]
  }
}

module nwAvm 'br/public:avm/res/network/network-watcher:0.5.1' = {
  name: 'avm-${uniqueString(deployment().name, nwName, 'nw')}'
  params: {
    name: nwName
    location: location
    tags: tags
    enableTelemetry: enableAvmTelemetry
  }
}

resource nw 'Microsoft.Network/networkWatchers@2024-10-01' existing = {
  name: nwName
}

resource flowLog 'Microsoft.Network/networkWatchers/flowLogs@2024-10-01' = {
  parent: nw
  name: useLegacyNsgFlowLog ? 'fl-${workload}-${environment}' : 'fl-vnet-${workload}-${environment}'
  location: location
  tags: tags
  properties: {
    storageId: storage.id
    targetResourceId: useLegacyNsgFlowLog ? nsg.id : vnet.id
    enabled: true
    format: {
      type: 'JSON'
      version: 2
    }
    retentionPolicy: {
      days: 30
      enabled: true
    }
    flowAnalyticsConfiguration: {
      networkWatcherFlowAnalyticsConfiguration: {
        enabled: true
        workspaceResourceId: logWorkspace.id
        workspaceId: logWorkspace.properties.customerId
        workspaceRegion: logWorkspace.location
        trafficAnalyticsInterval: 10
      }
    }
  }
  dependsOn: [
    nwAvm
  ]
}

output networkWatcherName string = nw.name
output flowLogId string = flowLog.id
