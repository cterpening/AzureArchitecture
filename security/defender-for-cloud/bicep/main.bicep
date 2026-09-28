targetScope = 'subscription'

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------
@description('Azure region for resource deployment')
param location string = 'eastus2'

@description('Environment name')
param environment string = 'prod'

@description('Workload name')
param workload string = 'defender-cloud'

@description('Owner / security contact email')
param owner string = 'security-team@example.com'

@description('Cost center')
param costCenter string = 'CC-SEC-001'

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------
var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}
var prefix = 'dfc-${environment}'

// ---------------------------------------------------------------------------
// Resource Group (subscription-scope deploy)
// ---------------------------------------------------------------------------
resource resourceGroup 'Microsoft.Resources/resourceGroups@2022-09-01' = {
  name: 'rg-${prefix}'
  location: location
  tags: tags
}

// ---------------------------------------------------------------------------
// Module: Log Analytics + Defender + Policy (RG scope)
// ---------------------------------------------------------------------------
module security 'security.bicep' = {
  name: 'deploy-security'
  scope: resourceGroup
  params: {
    location: location
    prefix: prefix
    tags: tags
    owner: owner
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------
output resourceGroupName string = resourceGroup.name
output logAnalyticsId string = security.outputs.logAnalyticsId
