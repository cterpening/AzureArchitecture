@description('Project name used in resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'prod'

@description('Primary Azure region')
param location string = resourceGroup().location

@description('Secondary Azure region for DR')
param drLocation string = 'westus'

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 90

@description('Daily backup retention in days')
param backupRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Ops-Team'

@description('Cost center tag value')
param costCenter string = 'Operations'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var vaultPrimaryName = 'rsv-${projectName}-primary-${resourceSuffix}'
var vaultDrName = 'rsv-${projectName}-dr-${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var backupPolicyName = 'bp-vm-daily-${resourceSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// Primary Recovery Services Vault
module vaultPrimaryAvm 'br/public:avm/res/recovery-services/vault:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, vaultPrimaryName, 'vaultPrimary')}'
  params: {
    name: vaultPrimaryName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    softDeleteSettings: {
      softDeleteState: 'Enabled'
      softDeleteRetentionPeriodInDays: 14
      enhancedSecurityState: 'Enabled'
    }
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource vaultPrimary 'Microsoft.RecoveryServices/vaults@2023-04-01' existing = {
  name: vaultPrimaryName
}

// DR Recovery Services Vault in secondary region
module vaultDrAvm 'br/public:avm/res/recovery-services/vault:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, vaultDrName, 'vaultDr')}'
  params: {
    name: vaultDrName
    location: drLocation
    tags: union(commonTags, { Role: 'DisasterRecovery' })
    managedIdentities: {
      systemAssigned: true
    }
    softDeleteSettings: {
      softDeleteState: 'Enabled'
      softDeleteRetentionPeriodInDays: 14
      enhancedSecurityState: 'Enabled'
    }
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource vaultDr 'Microsoft.RecoveryServices/vaults@2023-04-01' existing = {
  name: vaultDrName
}

// VM Backup Policy — daily with weekly and monthly retention
resource backupPolicy 'Microsoft.RecoveryServices/vaults/backupPolicies@2023-04-01' = {
  name: backupPolicyName
  parent: vaultPrimary
  properties: {
    backupManagementType: 'AzureIaasVM'
    instantRpRetentionRangeInDays: 2
    schedulePolicy: {
      schedulePolicyType: 'SimpleSchedulePolicy'
      scheduleRunFrequency: 'Daily'
      scheduleRunTimes: ['2023-01-01T23:00:00Z']
    }
    retentionPolicy: {
      retentionPolicyType: 'LongTermRetentionPolicy'
      dailySchedule: {
        retentionTimes: ['2023-01-01T23:00:00Z']
        retentionDuration: {
          count: backupRetentionDays
          durationType: 'Days'
        }
      }
      weeklySchedule: {
        daysOfTheWeek: ['Sunday']
        retentionTimes: ['2023-01-01T23:00:00Z']
        retentionDuration: {
          count: 12
          durationType: 'Weeks'
        }
      }
      monthlySchedule: {
        retentionScheduleFormatType: 'Weekly'
        retentionScheduleWeekly: {
          daysOfTheWeek: ['Sunday']
          weeksOfTheMonth: ['Last']
        }
        retentionTimes: ['2023-01-01T23:00:00Z']
        retentionDuration: {
          count: 12
          durationType: 'Months'
        }
      }
    }
  }
  dependsOn: [
    vaultPrimaryAvm
  ]
}

// Diagnostic settings on primary vault
resource vaultPrimaryDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${vaultPrimaryName}'
  scope: vaultPrimary
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'AzureBackupReport'
        enabled: true
      }
      {
        category: 'CoreAzureBackup'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'Health'
        enabled: true
      }
    ]
  }
  dependsOn: [
    vaultPrimaryAvm
  ]
}

output vaultPrimaryId string = vaultPrimary.id
output vaultDrId string = vaultDr.id
output backupPolicyId string = backupPolicy.id
output logAnalyticsWorkspaceId string = logAnalytics.id
