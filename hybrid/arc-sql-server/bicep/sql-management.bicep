param host object
param machineLocation string
param osType string
var machineName = toLower(osType) == 'windows' ? host.machineName : fail('Windows SQL Server is required.')
resource machine 'Microsoft.HybridCompute/machines@2024-07-10' existing = { name: machineName }
var manage = contains(host, 'extension') && !empty(host.extension)
var license = manage ? host.extension.licenseType : ''
var chosenLicense = !manage || contains(['LicenseOnly','Paid','PAYG'], license) ? license : fail('Choose an explicit SQL Server entitlement.')
resource extension 'Microsoft.HybridCompute/machines/extensions@2024-07-10' = if (manage) {
  parent: machine
  name: 'WindowsAgent.SqlServer'
  location: machineLocation
  properties: {
    publisher: 'Microsoft.AzureData'
    type: 'WindowsAgent.SqlServer'
    typeHandlerVersion: '1.1'
    autoUpgradeMinorVersion: true
    enableAutomaticUpgrade: true
    settings: {
      SqlManagement: { IsEnabled: true }
      LicenseType: chosenLicense
      ExcludedSqlInstances: host.extension.?excludedInstances ?? []
    }
  }
}
module policy 'audit-definition.bicep' = {
  scope: subscription()
  name: 'arc-sql-policy-${uniqueString(machine.id)}'
  params: { machineId: machine.id, machineName: machine.name }
}
resource assignment 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  scope: machine
  name: 'arc-sql-health'
  properties: {
    displayName: 'Audit the Arc SQL extension'
    policyDefinitionId: policy.outputs.id
  }
}
