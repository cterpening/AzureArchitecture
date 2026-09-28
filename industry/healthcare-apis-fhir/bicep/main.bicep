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

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'PHI'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var workspaceName = 'hdws-${projectName}-${environment}-${resourceSuffix}'
var fhirServiceName = 'fhir-${projectName}-${environment}-${resourceSuffix}'
var dicomServiceName = 'dicom-${projectName}-${resourceSuffix}'
var storageAccountName = 'stfhir${projectName}${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'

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
resource healthWorkspace 'Microsoft.HealthcareApis/workspaces@2023-06-01' = {
  name: workspaceName
  location: location
  tags: commonTags
  properties: {}
}

// FHIR Service R4
resource fhirService 'Microsoft.HealthcareApis/workspaces/fhirservices@2023-06-01' = {
  name: fhirServiceName
  parent: healthWorkspace
  location: location
  tags: commonTags
  kind: 'fhir-R4'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    authenticationConfiguration: {
      authority: 'https://login.microsoftonline.com/${subscription().tenantId}'
      audience: 'https://${workspaceName}-${fhirServiceName}.fhir.azurehealthcareapis.com'
      smartProxyEnabled: false
    }
  }
}

// DICOM Service
resource dicomService 'Microsoft.HealthcareApis/workspaces/dicomservices@2023-06-01' = {
  name: dicomServiceName
  parent: healthWorkspace
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {}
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

output fhirServiceUrl string = 'https://${workspaceName}-${fhirServiceName}.fhir.azurehealthcareapis.com'
output dicomServiceId string = dicomService.id
output storageAccountName string = fhirStorage.name
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
