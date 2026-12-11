type commerceProfile = {
  cosmosAccount: string
  apimService: string
  catalogPrincipalId: string
  catalogHost: string
  ordersHost: string
  catalogAppId: string
  ordersAppId: string
}

param profile commerceProfile

resource cosmos 'Microsoft.DocumentDB/databaseAccounts@2024-11-15' existing = {
  name: profile.cosmosAccount
}

resource db 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2024-11-15' = {
  parent: cosmos
  name: 'commerce'
  properties: { resource: { id: 'commerce' } }
}

resource products 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2024-11-15' = {
  parent: db
  name: 'products'
  properties: {
    resource: {
      id: 'products'
      partitionKey: {
        kind: 'Hash'
        paths: ['/sku']
        version: 2
      }
    }
  }
}

resource reader 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-11-15' = {
  parent: cosmos
  name: guid(cosmos.id, 'commerce/products', profile.catalogPrincipalId, 'reader')
  properties: {
    roleDefinitionId: '${cosmos.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000001'
    scope: '${cosmos.id}/dbs/${db.name}/colls/${products.name}'
    principalId: profile.catalogPrincipalId
  }
}

resource gateway 'Microsoft.ApiManagement/service@2024-05-01' existing = {
  name: profile.apimService
}

var routes = [
  { name: 'catalog', host: profile.catalogHost, audience: profile.catalogAppId, spec: loadTextContent('../polyglot/catalog.openapi.json') }
  { name: 'orders', host: profile.ordersHost, audience: profile.ordersAppId, spec: loadTextContent('../polyglot/orders.openapi.json') }
]

resource apis 'Microsoft.ApiManagement/service/apis@2024-05-01' = [for route in routes: {
  parent: gateway
  name: 'commerce-${route.name}'
  properties: {
    displayName: 'Commerce ${route.name}'
    apiRevision: '1'
    path: 'shop/${route.name}'
    serviceUrl: 'https://${route.host}'
    protocols: ['https']
    subscriptionRequired: true
    format: 'openapi+json'
    value: route.spec
  }
}]

resource policies 'Microsoft.ApiManagement/service/apis/policies@2024-05-01' = [for (route, i) in routes: {
  parent: apis[i]
  name: 'policy'
  properties: {
    format: 'rawxml'
    value: replace(loadTextContent('../polyglot/backend-policy.xml'), '{application-id}', replace(replace(replace(route.audience, '&', '&amp;'), '"', '&quot;'), '<', '&lt;'))
  }
}]
