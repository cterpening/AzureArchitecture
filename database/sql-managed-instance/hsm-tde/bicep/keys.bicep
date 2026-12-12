param instanceName string
param versions string[]
param keyPrefix string
param keyUri string

resource instance 'Microsoft.Sql/managedInstances@2025-01-01' existing = { name: instanceName }
resource keys 'Microsoft.Sql/managedInstances/keys@2025-01-01' = [for version in versions: {
  parent: instance
  name: '${keyPrefix}${version}'
  properties: { serverKeyType: 'AzureKeyVault', uri: '${keyUri}/${version}' }
}]
