targetScope = 'resourceGroup'

@description('Project name used in resource naming (lowercase alphanumeric and hyphens, max 12 chars)')
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region for management-plane resources')
param location string = resourceGroup().location

@description('Additional tags to merge onto all resources')
param additionalTags object = {}

@description('Log Analytics workspace data retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 90

@description('Key Vault SKU')
@allowed(['standard', 'premium'])
param keyVaultSku string = 'standard'

@description('Enable GitOps (Flux v2) on Arc-enabled Kubernetes clusters')
param enableGitops bool = true

@description('GitOps repository URL')
param gitopsRepoUrl string = ''

@description('GitOps repository branch')
param gitopsRepoBranch string = 'main'

@description('GitOps repository path')
param gitopsRepoPath string = './clusters'

@description('Enable Azure Automation Update Management')
param enableUpdateManagement bool = true

@description('Enable Container Insights on Arc-enabled Kubernetes')
param enableContainerInsights bool = true

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'shared'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var namePrefix = '${projectName}-${environment}'

var defaultTags = {
  environment: environment
  application: projectName
  workload: 'azure-arc-hybrid'
  managedBy: 'bicep'
  owner: owner
  costCenter: costCenter
  dataClass: 'internal'
}

var tags = union(defaultTags, additionalTags)

module monitoring '../bicep/modules/monitoring.bicep' = {
  name: 'arc-monitoring'
  params: {
    namePrefix: namePrefix
    location: location
    logRetentionDays: logRetentionDays
    enableUpdateManagement: enableUpdateManagement
    tags: tags
  }
}

module keyVault '../bicep/modules/key-vault.bicep' = {
  name: 'arc-key-vault'
  params: {
    namePrefix: namePrefix
    location: location
    keyVaultSku: keyVaultSku
    environment: environment
    tags: tags
  }
}

module policy '../bicep/modules/policy.bicep' = {
  name: 'arc-policy'
  scope: subscription()
  params: {
    namePrefix: namePrefix
    location: location
  }
}

module arcKubernetes 'modules/arc-kubernetes.bicep' = {
  name: 'arc-kubernetes'
  params: {
    enableAvmTelemetry: enableAvmTelemetry

    namePrefix: namePrefix
    location: location
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
    enableGitops: enableGitops
    gitopsRepoUrl: gitopsRepoUrl
    gitopsRepoBranch: gitopsRepoBranch
    gitopsRepoPath: gitopsRepoPath
    enableContainerInsights: enableContainerInsights
    tags: tags
  }
}

output resourceGroupName string = resourceGroup().name
output logAnalyticsWorkspaceId string = monitoring.outputs.logAnalyticsWorkspaceId
output keyVaultUri string = keyVault.outputs.keyVaultUri
output keyVaultId string = keyVault.outputs.keyVaultId
