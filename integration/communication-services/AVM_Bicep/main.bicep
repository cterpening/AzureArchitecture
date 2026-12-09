targetScope = 'resourceGroup'

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------
@description('Azure region')
param location string = 'eastus2'

@description('Environment name')
param environment string = 'prod'

@description('Workload name')
param workload string = 'communication-services'

@description('Owner email')
param owner string = 'platform-team@example.com'

@description('Cost center code')
param costCenter string = 'CC-COMM-001'

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}
var prefix = 'acs-${environment}'

// ---------------------------------------------------------------------------
// Azure Communication Services
// ---------------------------------------------------------------------------
module communicationServiceAvm 'br/public:avm/res/communication/communication-service:0.6.0' = {
  name: 'avm-${uniqueString(deployment().name, 'acs-${prefix}', 'communicationService')}'
  params: {
    name: 'acs-${prefix}'
    location: 'global'
    tags: tags
    dataLocation: 'United States'
    enableTelemetry: enableAvmTelemetry
  }
}

resource communicationService 'Microsoft.Communication/communicationServices@2023-04-01' existing = {
  name: 'acs-${prefix}'
}

// ---------------------------------------------------------------------------
// Email Communication Service
// ---------------------------------------------------------------------------
resource emailService 'Microsoft.Communication/emailServices@2023-04-01' = {
  name: 'email-${prefix}'
  location: 'global'
  tags: tags
  properties: {
    dataLocation: 'United States'
  }
}

// ---------------------------------------------------------------------------
// Email Domain (Azure-managed)
// ---------------------------------------------------------------------------
resource emailDomain 'Microsoft.Communication/emailServices/domains@2023-04-01' = {
  name: 'AzureManagedDomain'
  parent: emailService
  location: 'global'
  tags: tags
  properties: {
    domainManagement: 'AzureManaged'
  }
}

// ---------------------------------------------------------------------------
// Storage Account (for call recording)
// ---------------------------------------------------------------------------
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'st${replace(prefix, '-', '')}acs'
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    allowBlobPublicAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

// ---------------------------------------------------------------------------
// Log Analytics Workspace
// ---------------------------------------------------------------------------
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'law-${prefix}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

// ---------------------------------------------------------------------------
// Diagnostic Settings on ACS
// ---------------------------------------------------------------------------
resource acsDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-acs'
  scope: communicationService
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        categoryGroup: 'allLogs'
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
  dependsOn: [
    communicationServiceAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------
output communicationServiceId string = communicationService.id
output emailServiceId string = emailService.id
output emailDomainSender string = emailDomain.properties.fromSenderDomain
output storageAccountName string = storageAccount.name
output logAnalyticsId string = logAnalytics.id
