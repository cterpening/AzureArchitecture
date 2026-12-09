// =============================================================================
// Azure Backup + Recovery Services Vault — Pattern #111
// Vault, VM backup policy, file share backup policy, diagnostics
// =============================================================================

@description('Project name used as a base for resource naming.')
param projectName string

@description('Deployment environment (e.g. dev, staging, prod).')
param environment string

@description('Azure region for all resources.')
param location string = resourceGroup().location

@description('Short suffix appended to resource names for uniqueness.')
param resourceSuffix string

@description('Immutability state for the vault (Disabled, Unlocked, Locked).')
param immutabilityState string = 'Disabled'

@description('Log Analytics workspace retention in days.')
param logRetentionDays int = 90

@description('Workload owner tag value.')
param owner string

@description('Cost centre tag value.')
param costCenter string

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var baseName = '${projectName}-${environment}-${resourceSuffix}'
var tags = {
  Project: projectName
  Environment: environment
  Owner: owner
  CostCenter: costCenter
  ManagedBy: 'Bicep'
  Pattern: 'backup-recovery-vault'
}

// ---------------------------------------------------------------------------
// Log Analytics Workspace (for diagnostics)
// ---------------------------------------------------------------------------

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-${baseName}'
  location: location
  tags: tags
  properties: {
    retentionInDays: logRetentionDays
    sku: {
      name: 'PerGB2018'
    }
  }
}

// ---------------------------------------------------------------------------
// Recovery Services Vault
// ---------------------------------------------------------------------------

module recoveryVaultAvm 'br/public:avm/res/recovery-services/vault:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, 'rsv-${baseName}', 'recoveryVault')}'
  params: {
    name: 'rsv-${baseName}'
    location: location
    tags: tags
    immutabilitySettingState: immutabilityState
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource recoveryVault 'Microsoft.RecoveryServices/vaults@2023-04-01' existing = {
  name: 'rsv-${baseName}'
}

// ---------------------------------------------------------------------------
// Vault backup storage configuration
// ---------------------------------------------------------------------------
resource vaultStorage 'Microsoft.RecoveryServices/vaults/backupstorageconfig@2023-04-01' = {
  parent: recoveryVault
  name: 'vaultstorageconfig'
  properties: {
    storageModelType: 'GeoRedundant'
    crossRegionRestoreFlag: true
  }
  dependsOn: [
    recoveryVaultAvm
  ]
}

// ---------------------------------------------------------------------------
// VM Backup Policy (daily 02:00, 30d daily, 12w weekly, 12m monthly)
// ---------------------------------------------------------------------------

resource vmBackupPolicy 'Microsoft.RecoveryServices/vaults/backupPolicies@2023-04-01' = {
  name: 'policy-vm-${baseName}'
  parent: recoveryVault
  properties: {
    backupManagementType: 'AzureIaasVM'
    instantRpRetentionRangeInDays: 2
    schedulePolicy: {
      schedulePolicyType: 'SimpleSchedulePolicy'
      scheduleRunFrequency: 'Daily'
      scheduleRunTimes: [
        '2000-01-01T02:00:00Z'
      ]
    }
    retentionPolicy: {
      retentionPolicyType: 'LongTermRetentionPolicy'
      dailySchedule: {
        retentionTimes: [
          '2000-01-01T02:00:00Z'
        ]
        retentionDuration: {
          count: 30
          durationType: 'Days'
        }
      }
      weeklySchedule: {
        daysOfTheWeek: [
          'Sunday'
        ]
        retentionTimes: [
          '2000-01-01T02:00:00Z'
        ]
        retentionDuration: {
          count: 12
          durationType: 'Weeks'
        }
      }
      monthlySchedule: {
        retentionScheduleFormatType: 'Daily'
        retentionScheduleDaily: {
          daysOfTheMonth: [
            {
              date: 1
              isLast: false
            }
          ]
        }
        retentionTimes: [
          '2000-01-01T02:00:00Z'
        ]
        retentionDuration: {
          count: 12
          durationType: 'Months'
        }
      }
    }
    timeZone: 'UTC'
  }
  dependsOn: [
    recoveryVaultAvm
  ]
}

// ---------------------------------------------------------------------------
// File Share Backup Policy (daily 02:00, 30d retention)
// ---------------------------------------------------------------------------

resource fileShareBackupPolicy 'Microsoft.RecoveryServices/vaults/backupPolicies@2023-04-01' = {
  name: 'policy-fs-${baseName}'
  parent: recoveryVault
  properties: {
    backupManagementType: 'AzureStorage'
    schedulePolicy: {
      schedulePolicyType: 'SimpleSchedulePolicy'
      scheduleRunFrequency: 'Daily'
      scheduleRunTimes: [
        '2000-01-01T02:00:00Z'
      ]
    }
    retentionPolicy: {
      retentionPolicyType: 'SimpleRetentionPolicy'
      retentionDuration: {
        count: 30
        durationType: 'Days'
      }
    }
    timeZone: 'UTC'
    workLoadType: 'AzureFileShare'
  }
  dependsOn: [
    recoveryVaultAvm
  ]
}

// ---------------------------------------------------------------------------
// Diagnostic Setting on Vault
// ---------------------------------------------------------------------------

resource diagnosticSetting 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${baseName}'
  scope: recoveryVault
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'AzureBackupReport'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
      {
        category: 'CoreAzureBackup'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
      {
        category: 'AddonAzureBackupJobs'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
    metrics: [
      {
        category: 'Health'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
  }
  dependsOn: [
    recoveryVaultAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output recoveryVaultId string = recoveryVault.id
output recoveryVaultName string = recoveryVault.name
output vmBackupPolicyId string = vmBackupPolicy.id
output fileShareBackupPolicyId string = fileShareBackupPolicy.id
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
