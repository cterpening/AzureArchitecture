extension radius

param environmentId string
param namespace string
param image string
param workloadName string = 'dispatch'
param journalTls bool = true

resource app 'Applications.Core/applications@2023-10-01-preview' = {
  name: workloadName
  location: 'global'
  properties: {
    environment: environmentId
    extensions: [ { kind: 'kubernetesNamespace', namespace: namespace } ]
  }
}
resource journal 'Applications.Datastores/redisCaches@2023-10-01-preview' = {
  name: '${workloadName}-journal'
  location: 'global'
  properties: {
    environment: environmentId
    application: app.id
  }
}
resource dispatch 'Applications.Core/containers@2023-10-01-preview' = {
  name: workloadName
  location: 'global'
  properties: {
    application: app.id
    container: {
      image: image
      env: { JOURNAL_TLS: { value: string(journalTls) } }
      ports: { http: { containerPort: 8080, port: 8080 } }
      readinessProbe: { kind: 'httpGet', containerPort: 8080, path: '/health' }
    }
    connections: { redis: { source: journal.id } }
  }
}
