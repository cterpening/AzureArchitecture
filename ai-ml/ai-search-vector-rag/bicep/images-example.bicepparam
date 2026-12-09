using './main.bicep'
param projectName = 'images'
param resourceSuffix = 'demo42'
param location = 'eastus2'
param imageServing = {
  foundryName: 'examplefoundry'
  foundryResourceGroup: 'rg-example-foundry'
  readerPrincipalId: '00000000-0000-0000-0000-000000000004'
}
