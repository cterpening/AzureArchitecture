@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 90

@description('Owner tag value')
param owner string = 'Clinical-Team'

@description('Cost center tag value')
param costCenter string = 'Healthcare'

func namePart(value string) string =>
  length(value) > 0 && empty(filter(
      range(0, length(value)),
      i => !contains('abcdefghijklmnopqrstuvwxyz0123456789', substring(value, i, 1))
    ))
    ? value
    : fail('Use lowercase letters and digits for projectName and resourceSuffix.')

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'PHI'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var workspaceNameCandidate = 'hdws${namePart(projectName)}${environment}${namePart(resourceSuffix)}'
var workspaceName = length(workspaceNameCandidate) <= 24
  ? workspaceNameCandidate
  : '${take(workspaceNameCandidate, 11)}${uniqueString(workspaceNameCandidate)}'
var fhirServiceNameCandidate = 'fhir-${projectName}-${environment}-${resourceSuffix}'
var fhirServiceName = length(fhirServiceNameCandidate) <= 24
  ? fhirServiceNameCandidate
  : '${take(fhirServiceNameCandidate, 11)}${uniqueString(fhirServiceNameCandidate)}'
var dicomServiceNameCandidate = 'dicom-${projectName}-${resourceSuffix}'
var dicomServiceName = length(dicomServiceNameCandidate) <= 24
  ? dicomServiceNameCandidate
  : '${take(dicomServiceNameCandidate, 11)}${uniqueString(dicomServiceNameCandidate)}'
var fhirUrl = 'https://${workspaceName}-${fhirServiceName}.fhir.azurehealthcareapis.com'
var storageAccountNameCandidate = 'stfhir${projectName}${resourceSuffix}'
var storageAccountName = length(storageAccountNameCandidate) <= 24
  ? storageAccountNameCandidate
  : '${take(storageAccountNameCandidate, 11)}${uniqueString(storageAccountNameCandidate)}'
var keyVaultNameCandidate = 'kv-${projectName}-${resourceSuffix}'
var keyVaultName = length(keyVaultNameCandidate) <= 24
  ? keyVaultNameCandidate
  : '${take(keyVaultNameCandidate, 11)}${uniqueString(keyVaultNameCandidate)}'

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

// Azure Health Data Services Workspace
// The workspace retains its original public network access. Private endpoints and service-specific controls remain separately configured.
module healthWorkspaceAvm 'br/public:avm/res/healthcare-apis/workspace:0.5.0' = {
  name: 'avm-${uniqueString(deployment().name, workspaceName, 'healthWorkspace')}'
  params: {
    publicNetworkAccess: 'Enabled'
    name: workspaceName
    location: location
    tags: commonTags
    enableTelemetry: enableAvmTelemetry
  }
}

resource healthWorkspace 'Microsoft.HealthcareApis/workspaces@2024-03-31' existing = {
  name: workspaceName
}

// FHIR Service R4
resource fhirService 'Microsoft.HealthcareApis/workspaces/fhirservices@2024-03-31' = {
  name: fhirServiceName
  parent: healthWorkspace
  location: location
  tags: commonTags
  kind: 'fhir-R4'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    exportConfiguration: {
      storageAccountName: fhirStorage.name
    }
    authenticationConfiguration: {
      authority: '${az.environment().authentication.loginEndpoint}${subscription().tenantId}'
      audience: fhirUrl
      smartProxyEnabled: false
    }
  }
  dependsOn: [
    healthWorkspaceAvm
  ]
}

// DICOM Service
resource dicomService 'Microsoft.HealthcareApis/workspaces/dicomservices@2024-03-31' = {
  name: dicomServiceName
  parent: healthWorkspace
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {}
  dependsOn: [
    healthWorkspaceAvm
  ]
}

// Storage for FHIR bulk export
resource fhirStorage 'Microsoft.Storage/storageAccounts@2022-09-01' = {
  name: storageAccountName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource exportContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = {
  name: '${storageAccountName}/default/fhir-exports'
  dependsOn: [fhirStorage]
  properties: {
    publicAccess: 'None'
  }
}

resource fhirExporter 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(fhirStorage.id, fhirService.id, 'Storage Blob Data Contributor')
  scope: fhirStorage
  properties: {
    principalId: fhirService.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
    )
  }
}

// Key Vault Premium (for CMK and FHIR secrets)
resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'premium'
    }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
  }
}

// Diagnostic settings
resource fhirDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-fhir-${resourceSuffix}'
  scope: fhirService
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'AuditLogs'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

output fhirServiceUrl string = fhirUrl
output dicomServiceId string = dicomService.id
output storageAccountName string = fhirStorage.name
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
