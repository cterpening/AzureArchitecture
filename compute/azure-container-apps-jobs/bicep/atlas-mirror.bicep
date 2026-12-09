param location string
param environment string
param environmentId string
param tags object
@export()
@sealed()
type MirrorSettings = {
  image: string
  identityId: string
  identityClientId: string
  atlasSecretUri: string
  sourceDatabase: string
  sourceCollection: string
  workspaceId: string
  mirrorId: string
  tableName: string
  cron: string?
}
param settings MirrorSettings

var environmentVariables = {
  AZURE_CLIENT_ID: settings.identityClientId
  ATLAS_DATABASE: settings.sourceDatabase
  ATLAS_COLLECTION: settings.sourceCollection
  FABRIC_WORKSPACE_ID: settings.workspaceId
  FABRIC_MIRROR_ID: settings.mirrorId
  FABRIC_TABLE: settings.tableName
}

resource job 'Microsoft.App/jobs@2024-03-01' = {
  name: 'job-atlas-mirror-${environment}'
  location: location
  tags: tags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: { '${settings.identityId}': {} }
  }
  properties: {
    environmentId: environmentId
    configuration: {
      triggerType: 'Schedule'
      replicaTimeout: 600
      replicaRetryLimit: 1
      scheduleTriggerConfig: {
        cronExpression: settings.?cron ?? '*/5 * * * *'
        parallelism: 1
        replicaCompletionCount: 1
      }
      registries: [{ server: first(split(settings.image, '/')), identity: settings.identityId }]
      secrets: [{ name: 'atlas-uri', keyVaultUrl: settings.atlasSecretUri, identity: settings.identityId }]
    }
    template: {
      containers: [{
        name: 'mirror'
        image: settings.image
        resources: { cpu: json('0.5'), memory: '1Gi' }
        env: concat([{ name: 'ATLAS_URI', secretRef: 'atlas-uri' }], map(items(environmentVariables), kv => {name: kv.key, value: kv.value}))
      }]
    }
  }
}
