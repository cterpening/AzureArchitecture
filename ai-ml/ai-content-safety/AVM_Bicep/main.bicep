targetScope = 'resourceGroup'

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------
@description('Azure region')
param location string = 'eastus2'

@description('Environment name')
param environment string = 'prod'

@description('Workload name')
param workload string = 'ai-content-safety'

@description('Owner email')
param owner string = 'platform-team@example.com'

@description('Cost center')
param costCenter string = 'CC-AI-002'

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
  DataClassification: 'Confidential'
}
var prefix = 'acs-safe-${environment}'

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
// Virtual Network + Subnet for Private Endpoints
// ---------------------------------------------------------------------------
resource vnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: 'vnet-${prefix}'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'snet-pe'
        properties: {
          addressPrefix: '10.0.1.0/24'
          privateEndpointNetworkPolicies: 'Disabled'
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Azure AI Content Safety
// ---------------------------------------------------------------------------
module contentSafetyAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'contentSafety-${uniqueString(deployment().name)}'
  params: {
    name: 'cogs-${prefix}'
    location: location
    tags: tags
    sku: 'S0'
    managedIdentities: { systemAssigned: true }
    kind: 'ContentSafety'
    publicNetworkAccess: 'Disabled'
    networkAcls: {
      defaultAction: 'Deny'
    }
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource contentSafety 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: 'cogs-${prefix}'
}

// ---------------------------------------------------------------------------
// Diagnostic Settings on Content Safety
// ---------------------------------------------------------------------------
resource csDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-content-safety'
  scope: contentSafety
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
  dependsOn: [contentSafetyAvm]
}

// ---------------------------------------------------------------------------
// Private Endpoint for Content Safety
// ---------------------------------------------------------------------------
resource contentSafetyPE 'Microsoft.Network/privateEndpoints@2023-05-01' = {
  name: 'pe-${prefix}-cs'
  location: location
  tags: tags
  properties: {
    subnet: {
      id: '${vnet.id}/subnets/snet-pe'
    }
    privateLinkServiceConnections: [
      {
        name: 'psc-content-safety'
        properties: {
          privateLinkServiceId: contentSafety.id
          groupIds: [
            'account'
          ]
        }
      }
    ]
  }
  dependsOn: [contentSafetyAvm]
}

// ---------------------------------------------------------------------------
// Azure OpenAI (moderation pipeline partner)
// ---------------------------------------------------------------------------
module openAIAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'openAI-${uniqueString(deployment().name)}'
  params: {
    name: 'oai-${prefix}'
    location: location
    tags: tags
    sku: 'S0'
    managedIdentities: { systemAssigned: true }
    kind: 'OpenAI'
    publicNetworkAccess: 'Disabled'
    networkAcls: {
      defaultAction: 'Deny'
    }
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource openAI 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: 'oai-${prefix}'
}

resource gpt4oDeployment 'Microsoft.CognitiveServices/accounts/deployments@2023-05-01' = {
  name: 'gpt-4o'
  parent: openAI
  sku: {
    name: 'Standard'
    capacity: 10
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: 'gpt-4o'
      version: '2024-11-20' // rev B: pinned from 2024-05-13
    }
  }
  dependsOn: [openAIAvm]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------
output contentSafetyEndpoint string = contentSafetyAvm.outputs.endpoint
output contentSafetyId string = contentSafetyAvm.outputs.resourceId
output openAIEndpoint string = openAIAvm.outputs.endpoint
output logAnalyticsId string = logAnalytics.id
