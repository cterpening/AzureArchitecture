param name string
param location string = resourceGroup().location
param environmentId string
param registryHost string
param registryIdentityId string
param licensedImage string

var digest = last(split(licensedImage, '@sha256:'))
var invalidDigits = reduce(['0','1','2','3','4','5','6','7','8','9','a','b','c','d','e','f'], digest, (remaining, digit) => replace(remaining, digit, ''))
resource job 'Microsoft.App/jobs@2024-03-01' = {
  name: name
  location: location
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: { '${registryIdentityId}': {} }
  }
  properties: {
    environmentId: environmentId
    configuration: {
      triggerType: 'Manual'
      replicaTimeout: 600
      replicaRetryLimit: 0
      manualTriggerConfig: { parallelism: 1, replicaCompletionCount: 1 }
      registries: [{ server: registryHost, identity: registryIdentityId }]
    }
    template: {
      containers: [{
        name: 'raincode'
        image: startsWith(licensedImage, '${registryHost}/') && contains(licensedImage, '@sha256:') && length(digest) == 64 && empty(invalidDigits) ? licensedImage : fail('Specify an approved image digest in the selected registry.')
        resources: { cpu: 1, memory: '2Gi' }
      }]
    }
  }
}
output jobId string = job.id
