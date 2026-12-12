@description('Region of the VMs to protect.')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'vm-backup'
param owner string = 'platform-team@example.com'
param costCenter string = 'CC-000'
param dataClassification string = 'Internal'
param tags object = {}
param backupTimezone string = 'UTC'
@minValue(7)
@maxValue(9999)
param dailyRetention int = 7
@minValue(1)
@maxValue(5163)
param weeklyRetention int = 4
@minValue(1)
@maxValue(1188)
param monthlyRetention int = 12

type VirtualMachine = {
  @minLength(1)
  resourceGroup: string
  @minLength(1)
  name: string
}

@description('Distinct existing Azure VMs in the vault subscription and region. The empty default enrolls no machines.')
param protectedVms VirtualMachine[] = []
type IndependentCopy = {
  guardId: string
  operatorGroup: string
  lockAfterTest: bool
}
param independentCopy IndependentCopy?
param enableMonitoring bool = true
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = take(uniqueString(resourceGroup().id, workload, environment), 8)
var prefix = '${workload}-${environment}-${suffix}'
var resourceTags = union(
  {
    Environment: environment
    Workload: workload
    ManagedBy: 'Bicep'
    Owner: owner
    CostCenter: costCenter
    DataClassification: dataClassification
  },
  tags
)
// This API represents the time of day with a full timestamp interpreted in backupTimezone.
var backupTimes = ['2024-01-01T02:00:00Z']

module vaultAvm 'br/public:avm/res/recovery-services/vault:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, 'rsv-${prefix}', 'vault')}'
  params: {
    name: 'rsv-${prefix}'
    location: location
    tags: resourceTags
    immutabilitySettingState: independentCopy == null ? null : (independentCopy!.lockAfterTest ? 'Locked' : 'Unlocked')
    softDeleteSettings: {
      softDeleteState: 'Enabled'
      enhancedSecurityState: 'Enabled'
      softDeleteRetentionPeriodInDays: 14
    }
    publicNetworkAccess: 'Enabled'
    redundancySettings: { standardTierStorageRedundancy: 'GeoRedundant', crossRegionRestore: 'Enabled' }
    enableTelemetry: enableAvmTelemetry
  }
}

resource vault 'Microsoft.RecoveryServices/vaults@2024-04-01' existing = {
  name: 'rsv-${prefix}'
}

var backupRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '00c29273-979b-4161-815c-10b084fb9324')
resource copyOperator 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (independentCopy != null) {
  name: guid(vault.id, independentCopy!.operatorGroup, backupRole)
  scope: vault
  dependsOn: [vaultAvm]
  properties: {
    principalId: independentCopy!.operatorGroup
    principalType: 'Group'
    roleDefinitionId: backupRole
  }
}
resource proxy 'Microsoft.RecoveryServices/vaults/backupResourceGuardProxies@2024-04-01' = if (independentCopy != null) {
  name: 'vaultResourceGuardProxy'
  parent: vault
  dependsOn: [vaultAvm]
  properties: { resourceGuardResourceId: independentCopy!.guardId }
}
resource policy 'Microsoft.RecoveryServices/vaults/backupPolicies@2024-04-01' = {
  parent: vault
  name: 'policy-vm-daily-${prefix}'
  properties: {
    backupManagementType: 'AzureIaasVM'
    policyType: 'V1'
    timeZone: backupTimezone
    instantRpRetentionRangeInDays: 2
    schedulePolicy: {
      schedulePolicyType: 'SimpleSchedulePolicy'
      scheduleRunFrequency: 'Daily'
      scheduleRunTimes: backupTimes
    }
    retentionPolicy: {
      retentionPolicyType: 'LongTermRetentionPolicy'
      dailySchedule: {
        retentionTimes: backupTimes
        retentionDuration: { count: dailyRetention, durationType: 'Days' }
      }
      weeklySchedule: {
        daysOfTheWeek: ['Sunday']
        retentionTimes: backupTimes
        retentionDuration: { count: weeklyRetention, durationType: 'Weeks' }
      }
      monthlySchedule: {
        retentionScheduleFormatType: 'Weekly'
        retentionScheduleWeekly: { daysOfTheWeek: ['Sunday'], weeksOfTheMonth: ['First'] }
        retentionTimes: backupTimes
        retentionDuration: { count: monthlyRetention, durationType: 'Months' }
      }
    }
  }
  dependsOn: [
    proxy
    vaultAvm
  ]
}

resource protectedItems 'Microsoft.RecoveryServices/vaults/backupFabrics/protectionContainers/protectedItems@2024-04-01' = [
  for vm in protectedVms: {
    name: '${vault.name}/Azure/iaasvmcontainer;iaasvmcontainerv2;${vm.resourceGroup};${vm.name}/vm;iaasvmcontainerv2;${vm.resourceGroup};${vm.name}'
    properties: {
      protectedItemType: 'Microsoft.Compute/virtualMachines'
      sourceResourceId: resourceId(
        subscription().subscriptionId,
        vm.resourceGroup,
        'Microsoft.Compute/virtualMachines',
        vm.name
      )
      policyId: policy.id
    }
    dependsOn: [
      vaultAvm
    ]
  }
]

resource workspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
  name: 'log-${prefix}'
  location: location
  tags: resourceTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: logRetentionDays }
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'diag-vault'
  scope: vault
  properties: {
    workspaceId: workspace!.id
    logs: [{ categoryGroup: 'allLogs', enabled: true }]
  }
  dependsOn: [
    vaultAvm
  ]
}

output vaultId string = vault.id
output policyId string = policy.id
