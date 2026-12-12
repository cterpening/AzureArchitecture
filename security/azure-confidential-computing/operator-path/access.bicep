param vmName string
param nicName string
param bastionSubnetId string
param operatorId string
param workspaceId string
param location string
param tags object

resource vm 'Microsoft.Compute/virtualMachines@2023-03-01' existing = { name: vmName }
resource nic 'Microsoft.Network/networkInterfaces@2024-05-01' existing = { name: nicName }
var bastionName = 'bas-${vmName}'
resource ip 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'pip-${bastionName}'
  location: location
  tags: tags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}
resource bastion 'Microsoft.Network/bastionHosts@2024-05-01' = {
  name: bastionName
  location: location
  tags: tags
  sku: { name: 'Standard' }
  properties: {
    enableTunneling: true
    enableIpConnect: false
    enableShareableLink: false
    scaleUnits: 2
    ipConfigurations: [{
      name: 'gateway'
      properties: {
        subnet: { id: bastionSubnetId }
        publicIPAddress: { id: ip.id }
        privateIPAllocationMethod: 'Dynamic'
      }
    }]
  }
}
var reader = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'acdd72a7-3385-48ef-bd42-f606fba81ae7')
resource readBastion 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: bastion
  name: guid(bastion.id, operatorId, reader)
  properties: { principalId: operatorId, principalType: 'Group', roleDefinitionId: reader }
}
resource readVm 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: vm
  name: guid(vm.id, operatorId, reader)
  properties: { principalId: operatorId, principalType: 'Group', roleDefinitionId: reader }
}
resource readNic 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: nic
  name: guid(nic.id, operatorId, reader)
  properties: { principalId: operatorId, principalType: 'Group', roleDefinitionId: reader }
}
var userLogin = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'fb879df8-f326-4884-b1cf-06f3ad86be52')
resource login 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: vm
  name: guid(vm.id, operatorId, userLogin)
  properties: { principalId: operatorId, principalType: 'Group', roleDefinitionId: userLogin }
}
resource entra 'Microsoft.Compute/virtualMachines/extensions@2023-03-01' = {
  parent: vm
  name: 'AADSSHLoginForLinux'
  location: location
  tags: tags
  properties: {
    publisher: 'Microsoft.Azure.ActiveDirectory'
    type: 'AADSSHLoginForLinux'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
  }
}
resource agent 'Microsoft.Compute/virtualMachines/extensions@2023-03-01' = {
  parent: vm
  name: 'AzureMonitorLinuxAgent'
  location: location
  tags: tags
  properties: {
    publisher: 'Microsoft.Azure.Monitor'
    type: 'AzureMonitorLinuxAgent'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    enableAutomaticUpgrade: true
  }
  dependsOn: [entra]
}
resource audit 'Microsoft.Insights/dataCollectionRules@2023-03-11' = {
  name: 'dcr-${vmName}-ssh'
  location: location
  kind: 'Linux'
  tags: tags
  properties: {
    dataSources: {
      syslog: [{
        name: 'guest-auth'
        streams: ['Microsoft-Syslog']
        facilityNames: ['auth', 'authpriv']
        logLevels: ['Info', 'Notice', 'Warning', 'Error', 'Critical', 'Alert', 'Emergency']
      }]
    }
    destinations: { logAnalytics: [{name: 'workspace', workspaceResourceId: workspaceId}] }
    dataFlows: [{streams: ['Microsoft-Syslog'], destinations: ['workspace']}]
  }
}
resource association 'Microsoft.Insights/dataCollectionRuleAssociations@2023-03-11' = {
  scope: vm
  name: 'operator-audit'
  properties: { dataCollectionRuleId: audit.id }
}
resource sessionLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: bastion
  name: 'operator-session-audit'
  properties: {
    workspaceId: workspaceId
    logs: [{ category: 'BastionAuditLogs', enabled: true }]
  }
}
output bastionHost string = bastion.name
