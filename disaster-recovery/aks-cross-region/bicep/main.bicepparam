using './main.bicep'

// Both clusters incur compute and network charges.
param deployClusters = true
param locationPrimary = 'eastus'
param locationSecondary = 'westus2'
param systemNodeCount = 3
