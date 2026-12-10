param machineName string
param machineLocation string
param osType string
param baseName string
param workspaceId string
param workspaceLocation string
param tags object

var profiles = {
  linux: {
    kind: 'Linux'
    counters: [
      'Processor(*)\\% Processor Time'
      'Memory(*)\\Available MBytes Memory'
    ]
  }
  windows: {
    kind: 'Windows'
    counters: [
      '\\Processor Information(_Total)\\% Processor Time'
      '\\Memory\\Available MBytes'
    ]
  }
}
var profile = profiles[toLower(osType)]
var agentType = 'AzureMonitor${profile.kind}Agent'

resource machine 'Microsoft.HybridCompute/machines@2024-07-10' existing = {
  name: machineName
}

resource agent 'Microsoft.HybridCompute/machines/extensions@2024-07-10' = {
  parent: machine
  name: agentType
  location: machineLocation
  tags: tags
  properties: {
    publisher: 'Microsoft.Azure.Monitor'
    type: agentType
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    enableAutomaticUpgrade: true
  }
}

resource rule 'Microsoft.Insights/dataCollectionRules@2023-03-11' = {
  name: 'dcr-${baseName}-arc'
  location: workspaceLocation
  kind: profile.kind
  tags: tags
  properties: {
    dataSources: {
      performanceCounters: [
        {
          name: 'guestCpuMemory'
          streams: ['Microsoft-Perf']
          samplingFrequencyInSeconds: 60
          counterSpecifiers: profile.counters
        }
      ]
    }
    destinations: {
      logAnalytics: [
        {
          name: 'baselineWorkspace'
          workspaceResourceId: workspaceId
        }
      ]
    }
    dataFlows: [
      {
        streams: ['Microsoft-Perf']
        destinations: ['baselineWorkspace']
      }
    ]
  }
}

resource association 'Microsoft.Insights/dataCollectionRuleAssociations@2023-03-11' = {
  name: 'baseline-perf-${baseName}'
  scope: machine
  properties: {
    dataCollectionRuleId: rule.id
  }
}
