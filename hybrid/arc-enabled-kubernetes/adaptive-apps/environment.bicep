extension radius

param name string
param namespace string
param recipeUrl string
@description('JSON object of nonsecret recipe settings. Radius DeploymentTemplate supports string parameter values.')
param settingsJson string = '{}'

resource target 'Applications.Core/environments@2023-10-01-preview' = {
  name: name
  location: 'global'
  properties: {
    compute: { kind: 'kubernetes', resourceId: 'self', namespace: namespace }
    recipes: {
      'Applications.Datastores/redisCaches': {
        default: { templateKind: 'terraform', templatePath: recipeUrl, parameters: json(settingsJson) }
      }
    }
  }
}
output environmentId string = target.id
