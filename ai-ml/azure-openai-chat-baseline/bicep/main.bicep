// Azure OpenAI Chat Baseline Architecture
// This Bicep template deploys a complete chat application using Azure OpenAI with RAG pattern

targetScope = 'subscription'

// Parameters
@description('Name of the project')
param projectName string

@description('Environment name (dev, test, prod)')
param environment string

@description('Azure region for resources')
param location string = 'eastus'

@description('Tags to apply to all resources')
param tags object = {}

// Azure OpenAI Configuration
@description('Azure OpenAI SKU')
@allowed(['S0'])
param openaiSkuName string = 'S0'

@description('GPT model name — select a model supported in your region and deployment SKU')
param gptModelName string = 'gpt-4o'

@description('GPT model version — 2024-11-20 for gpt-4o')
param gptModelVersion string = '2024-11-20'

@description('GPT deployment capacity (TPM in thousands)')
param gptDeploymentCapacity int = 10

@description('Embedding model name — text-embedding-3-large replaces text-embedding-ada-002')
param embeddingModelName string = 'text-embedding-3-large'

@description('Embedding model version')
param embeddingModelVersion string = '1'

@description('Embedding deployment capacity')
param embeddingDeploymentCapacity int = 10

// Cognitive Search Configuration
@description('Cognitive Search SKU')
@allowed(['basic', 'standard', 'standard2', 'standard3', 'storage_optimized_l1', 'storage_optimized_l2'])
param searchSku string = 'standard'

@description('Number of search replicas')
param searchReplicaCount int = 1

@description('Number of search partitions')
param searchPartitionCount int = 1

@description('Enable semantic search')
param enableSemanticSearch bool = true

// Cosmos DB Configuration
@description('Cosmos DB consistency level')
@allowed(['Eventual', 'ConsistentPrefix', 'Session', 'BoundedStaleness', 'Strong'])
param cosmosConsistencyLevel string = 'Session'

// Storage Configuration
@description('Storage account replication type')
@allowed(['LRS', 'GRS', 'RAGRS', 'ZRS', 'GZRS', 'RAGZRS'])
param storageReplicationType string = 'LRS'

// App Service Configuration
@description('App Service SKU')
param appServiceSku string = 'P1v3'

// Networking Configuration
@description('Enable private endpoints')
param enablePrivateEndpoints bool = false

@description('Virtual network address space')
param vnetAddressSpace string = '10.0.0.0/16'

@description('Allowed IP addresses for firewall rules')
param allowedIpAddresses array = []

@description('Allowed origins for CORS')
param allowedOrigins array = ['*']

// Security Configuration
@description('Enable Azure Content Safety')
param enableContentSafety bool = false

// Monitoring Configuration
@description('Log retention in days')
param logRetentionDays int = 30

// Variables
var resourceGroupName = 'rg-${projectName}-${environment}'
var uniqueSuffix = uniqueString(subscription().subscriptionId, resourceGroupName)
var commonTags = union(tags, {
  Project: projectName
  Environment: environment
  ManagedBy: 'Bicep'
})

// Resource Group
resource rg 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: resourceGroupName
  location: location
  tags: commonTags
}

// Note: This is a simplified Bicep template
// For a complete implementation, you would need to add all resources similar to the Terraform configuration
// This includes: Azure OpenAI, Cognitive Search, Cosmos DB, Storage, App Service, Key Vault, Monitoring, etc.

// Outputs
output resourceGroupName string = rg.name
output location string = rg.location
output message string = 'Resource group created. Add remaining resources based on Terraform configuration.'