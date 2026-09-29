@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'security-team@example.com'
@description('Cost center')
param costCenter string = 'CC-SEC-003'

var tags = {
  Environment: environment
  Workload: 'attestation'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'confidential'
}

resource attestationProvider 'Microsoft.Attestation/attestationProviders@2021-06-01' = {
  name: 'attest${environment}'
  location: location
  tags: tags
  properties: {}
}

output attestationUri string = attestationProvider.properties.attestUri
