using './main.bicep'

param projectName = 'openai-chat'
param environment = 'dev'
param location = 'eastus'
param deployWorkload = true
param enablePrivateEndpoints = true
// These aliases stay independent of the model names and versions in main.bicep.
param gptDeploymentName = 'chat-regional'
param embeddingDeploymentName = 'embedding-regional'
