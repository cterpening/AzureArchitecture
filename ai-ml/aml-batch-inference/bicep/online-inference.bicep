param clusterName string
param privateFqdn string
param certificateName string

resource cluster 'Microsoft.ContainerService/managedClusters@2024-10-01' existing = { name: clusterName }
resource router 'Microsoft.KubernetesConfiguration/extensions@2023-05-01' = {
  name: 'azureml-inference'
  scope: cluster
  properties: {
    extensionType: 'Microsoft.AzureML.Kubernetes'
    autoUpgradeMinorVersion: true
    configurationSettings: {
      enableTraining: 'False'
      enableInference: 'True'
      inferenceRouterServiceType: 'loadBalancer'
      internalLoadBalancerProvider: 'azure'
      allowInsecureConnections: 'False'
      sslSecret: certificateName
      sslCname: privateFqdn
    }
  }
}
