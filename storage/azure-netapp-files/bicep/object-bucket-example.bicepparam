using './main.bicep'

param producerExport = { clientCidr: '10.10.2.15/32' }

// Replace these bindings before enabling access to a populated volume.
param objectBucket = {
  name: 'published-files'
  path: '/published'
  fqdn: 'objects.example.test'
  uid: 1500
  gid: 1501
  certificateVaultUri: 'https://cert-example.vault.azure.net'
  certificateName: 'netapp-server'
  credentialsVaultUri: 'https://s3-example.vault.azure.net'
  credentialsSecret: 'published-bucket'
  fabricWorkspaceId: '00000000-0000-0000-0000-000000000003'
  fabricGatewayId: '00000000-0000-0000-0000-000000000004'
}
