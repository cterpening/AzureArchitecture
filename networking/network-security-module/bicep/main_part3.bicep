 (!empty(logAnalyticsWorkspaceId)) {
  name: '${nsgWebName}-diagnostics'
  scope: nsgWeb
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'NetworkSecurityGroupEvent'
        enabled: true
      }
      {
        category: 'NetworkSecurityGroupRuleCounter'
        enabled: true
      }
    ]
  }
}

resource nsgAppDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: '${nsgAppName}-diagnostics'
  scope: nsgApp
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'NetworkSecurityGroupEvent'
        enabled: true
      }
      {
        category: 'NetworkSecurityGroupRuleCounter'
        enabled: true
      }
    ]
  }
}

resource nsgDataDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: '${nsgDataName}-diagnostics'
  scope: nsgData
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'NetworkSecurityGroupEvent'
        enabled: true
      }
      {
        category: 'NetworkSecurityGroupRuleCounter'
        enabled: true
      }
    ]
  }
}

resource nsgMgmtDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: '${nsgMgmtName}-diagnostics'
  scope: nsgMgmt
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'NetworkSecurityGroupEvent'
        enabled: true
      }
      {
        category: 'NetworkSecurityGroupRuleCounter'
        enabled: true
      }
    ]
  }
}

// ============================================================================
// NSG FLOW LOGS (via Network Watcher)
// ============================================================================
// Note: Network Watcher must exist in the region. This creates flow log resources.

resource nsgWebFlowLogs 'Microsoft.Network/networkWatchers/flowLogs@2023-05-01' = if (enableFlowLogs && !empty(flowLogsStorageAccountId) && !empty(logAnalyticsWorkspaceId)) {
  name: 'NetworkWatcher_${location}/flowlogs-${nsgWebName}'
  properties: {
    targetResourceId: nsgWeb.id
    storageId: flowLogsStorageAccountId
    enabled: true
    retentionPolicy: {
      enabled: true
      days: flowLogsRetentionDays
    }
    flowAnalyticsConfiguration: {
      networkWatcherFlowAnalyticsConfiguration: {
        enabled: true
        workspaceResourceId: logAnalyticsWorkspaceId
        trafficAnalyticsInterval: 10
      }
    }
  }
}

resource nsgDataFlowLogs 'Microsoft.Network/networkWatchers/flowLogs@2023-05-01' = if (enableFlowLogs && !empty(flowLogsStorageAccountId) && !empty(logAnalyticsWorkspaceId)) {
  name: 'NetworkWatcher_${location}/flowlogs-${nsgDataName}'
  properties: {
    targetResourceId: nsgData.id
    storageId: flowLogsStorageAccountId
    enabled: true
    retentionPolicy: {
      enabled: true
      days: flowLogsRetentionDays
    }
    flowAnalyticsConfiguration: {
      networkWatcherFlowAnalyticsConfiguration: {
        enabled: true
        workspaceResourceId: logAnalyticsWorkspaceId
        trafficAnalyticsInterval: 10
      }
    }
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Virtual Network ID')
output vnetId string = vnet.id

@description('Virtual Network name')
output vnetName string = vnet.name

@description('Web subnet ID')
output webSubnetId string = '${vnet.id}/subnets/web-subnet'

@description('App subnet ID')
output appSubnetId string = '${vnet.id}/subnets/app-subnet'

@description('Data subnet ID')
output dataSubnetId string = '${vnet.id}/subnets/data-subnet'

@description('Management subnet ID')
output managementSubnetId string = '${vnet.id}/subnets/management-subnet'

@description('Web NSG ID')
output nsgWebId string = nsgWeb.id

@description('App NSG ID')
output nsgAppId string = nsgApp.id

@description('Data NSG ID')
output nsgDataId string = nsgData.id

@description('Management NSG ID')
output nsgMgmtId string = nsgMgmt.id
